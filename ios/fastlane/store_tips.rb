# frozen_string_literal: true

# The tip purchases of one app, brought in line with in_app_purchases.yml through the App Store Connect API
# (deliver doesn't cover in-app purchases). ADR 0061.

require "digest"
require "yaml"
require_relative "app_store_metadata"

class StoreTips
  BASE_TERRITORY = "USA"
  TYPE = "CONSUMABLE"

  def initialize(client:, root:)
    @client = client
    @catalog = YAML.safe_load(File.read(File.join(root, "in_app_purchases.yml"), encoding: "UTF-8"))
    @screenshot = File.join(root, AppStoreMetadata::REVIEW_SCREENSHOT)
  end

  # One line per thing that differs for `app` (:release or :beta). With `apply: true` it also writes it.
  # A purchase is found by its product ID, so running again never creates a second one.
  def sync(app_id:, app:, apply:)
    existing = @client.list("/v1/apps/#{app_id}/inAppPurchasesV2?limit=200")
                      .to_h { |item| [item.dig("attributes", "productId"), item] }
    @catalog.fetch("products").flat_map do |product|
      product_id = product.fetch("product_ids").fetch(app.to_s)
      Product.new(self, product, product_id, app_id, existing[product_id], apply).changes
    end
  end

  # Purchases App Store Connect still considers incomplete.
  def incomplete(app_id:)
    @client.list("/v1/apps/#{app_id}/inAppPurchasesV2?limit=200")
           .select { |item| item.dig("attributes", "state") == "MISSING_METADATA" }
           .map { |item| "#{item.dig('attributes', 'productId')}: App Store Connect still says Missing Metadata" }
  end

  attr_reader :client, :catalog, :screenshot

  def territory_ids
    @territory_ids ||= client.list("/v1/territories?limit=200").map { |item| item["id"] }
  end

  # The steps for one purchase. Without `apply` a missing purchase has no id, so everything below it is
  # reported as missing without being read.
  class Product
    def initialize(tips, product, product_id, app_id, existing, apply)
      @tips = tips
      @client = tips.client
      @product = product
      @product_id = product_id
      @app_id = app_id
      @existing = existing
      @id = existing && existing["id"]
      @apply = apply
      @lines = []
    end

    def changes
      purchase
      localizations
      availability
      price
      review_screenshot
      @lines
    end

    private

    # Records a difference and, when applying, writes it.
    def change(text)
      @lines << "#{@product_id}: #{text}"
      yield if @apply
    end

    def ref
      { data: { type: "inAppPurchases", id: @id } }
    end

    def purchase
      wanted = { name: @product.fetch("reference_name"), reviewNote: @tips.catalog.fetch("review_note").strip }
      if @existing.nil?
        change("create the purchase (#{wanted[:name]})") { create(wanted) }
        return
      end

      attributes = @existing.fetch("attributes")
      type = attributes["inAppPurchaseType"]
      raise "#{@product_id} exists as #{type}, not #{TYPE}. Nothing more was changed for it." unless type == TYPE

      stale = wanted.reject { |key, value| attributes[key.to_s] == value }
      return if stale.empty?

      change("update #{stale.keys.join(', ')}") do
        @client.patch("/v2/inAppPurchases/#{@id}", data: { type: "inAppPurchases", id: @id, attributes: stale })
      end
    end

    def create(wanted)
      attributes = wanted.merge(productId: @product_id, inAppPurchaseType: TYPE, familySharable: false)
      response = @client.post("/v2/inAppPurchases", data: {
        type: "inAppPurchases",
        attributes: attributes,
        relationships: { app: { data: { type: "apps", id: @app_id } } }
      })
      @id = response.fetch("data").fetch("id")
    end

    def localizations
      remote = @id ? @client.list("/v2/inAppPurchases/#{@id}/inAppPurchaseLocalizations?limit=50") : []
      by_locale = remote.to_h { |item| [item.dig("attributes", "locale"), item] }
      @product.fetch("localizations").each do |locale, texts|
        wanted = { name: texts.fetch("name"), description: texts.fetch("description") }
        current = by_locale[locale]
        if current.nil?
          change("add the #{locale} texts") { add_localization(locale, wanted) }
        elsif wanted.any? { |key, value| current.dig("attributes", key.to_s) != value }
          change("update the #{locale} texts") { update_localization(current["id"], wanted) }
        end
      end
    end

    def add_localization(locale, wanted)
      @client.post("/v1/inAppPurchaseLocalizations", data: {
        type: "inAppPurchaseLocalizations",
        attributes: wanted.merge(locale: locale),
        relationships: { inAppPurchaseV2: ref }
      })
    end

    def update_localization(id, wanted)
      @client.patch("/v1/inAppPurchaseLocalizations/#{id}",
                    data: { type: "inAppPurchaseLocalizations", id: id, attributes: wanted })
    end

    # Set once: a narrower choice made later in App Store Connect is kept.
    def availability
      return if @id && @client.get("/v2/inAppPurchases/#{@id}/inAppPurchaseAvailability")&.dig("data")

      change("make it available in every country") do
        territories = @tips.territory_ids.map { |id| { type: "territories", id: id } }
        @client.post("/v1/inAppPurchaseAvailabilities", data: {
          type: "inAppPurchaseAvailabilities",
          attributes: { availableInNewTerritories: true },
          relationships: { inAppPurchase: ref, availableTerritories: { data: territories } }
        })
      end
    end

    def price
      wanted = @product.fetch("price_usd")
      current = current_price
      return if current && Float(current) == Float(wanted)

      change("set the price to $#{wanted}#{" (now $#{current})" if current}") { set_price(wanted) }
    end

    # The base territory's price, or nil when none is set.
    def current_price
      return nil unless @id

      schedule = @client.get("/v2/inAppPurchases/#{@id}/iapPriceSchedule")&.dig("data")
      return nil unless schedule

      response = @client.get("/v1/inAppPurchasePriceSchedules/#{schedule['id']}/manualPrices" \
                             "?filter[territory]=#{BASE_TERRITORY}&include=inAppPurchasePricePoint")
      point = Array(response&.dig("included")).find { |item| item["type"] == "inAppPurchasePricePoints" }
      point&.dig("attributes", "customerPrice")
    end

    def set_price(wanted)
      points = @client.list("/v2/inAppPurchases/#{@id}/pricePoints?filter[territory]=#{BASE_TERRITORY}&limit=8000")
      point = points.find { |item| Float(item.dig("attributes", "customerPrice")) == Float(wanted) }
      raise "#{@product_id}: App Store Connect has no $#{wanted} price point" unless point

      @client.post("/v1/inAppPurchasePriceSchedules",
                   data: {
                     type: "inAppPurchasePriceSchedules",
                     relationships: {
                       inAppPurchase: ref,
                       baseTerritory: { data: { type: "territories", id: BASE_TERRITORY } },
                       manualPrices: { data: [{ type: "inAppPurchasePrices", id: "${price}" }] }
                     }
                   },
                   included: [{
                     type: "inAppPurchasePrices",
                     id: "${price}",
                     attributes: { startDate: nil },
                     relationships: {
                       inAppPurchaseV2: ref,
                       inAppPurchasePricePoint: { data: { type: "inAppPurchasePricePoints", id: point["id"] } }
                     }
                   }])
    end

    def review_screenshot
      bytes = File.binread(@tips.screenshot)
      checksum = Digest::MD5.hexdigest(bytes)
      current = @id && @client.get("/v2/inAppPurchases/#{@id}/appStoreReviewScreenshot")&.dig("data")
      # An upload that stopped halfway leaves a screenshot without the checksum, which is replaced.
      return if current && current.dig("attributes", "sourceFileChecksum") == checksum

      change(current ? "replace the review screenshot" : "add the review screenshot") do
        @client.delete("/v1/inAppPurchaseAppStoreReviewScreenshots/#{current['id']}") if current
        upload_screenshot(bytes, checksum)
      end
    end

    def upload_screenshot(bytes, checksum)
      type = "inAppPurchaseAppStoreReviewScreenshots"
      reservation = @client.post("/v1/#{type}", data: {
        type: type,
        attributes: { fileName: File.basename(@tips.screenshot), fileSize: bytes.bytesize },
        relationships: { inAppPurchaseV2: ref }
      }).fetch("data")
      reservation.dig("attributes", "uploadOperations").each { |operation| @client.upload(operation, bytes) }
      @client.patch("/v1/#{type}/#{reservation['id']}",
                    data: { type: type, id: reservation["id"], attributes: { uploaded: true, sourceFileChecksum: checksum } })
    end
  end
end
