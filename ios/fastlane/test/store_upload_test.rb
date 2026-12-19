# frozen_string_literal: true

# Tests of fastlane/store_tips.rb and store_listing.rb against an in-memory App Store Connect.
# Run from ios/: ruby fastlane/test/store_upload_test.rb

require "minitest/autorun"
require "fileutils"
require "tmpdir"
require_relative "../store_listing"
require_relative "../store_tips"

# The tip endpoints, holding what was posted so that a second sync sees it.
class FakeTipStore
  attr_reader :writes, :purchases

  def initialize
    @purchases = {}
    @writes = []
    @next_id = 0
  end

  def list(path)
    case path
    when %r{/v1/apps/.*/inAppPurchasesV2} then @purchases.values.map { |p| p.slice("id", "attributes") }
    when %r{/v1/territories} then [{ "id" => "USA" }, { "id" => "FRA" }]
    when %r{/([^/]+)/inAppPurchaseLocalizations} then @purchases.fetch(Regexp.last_match(1))["localizations"]
    when %r{/pricePoints} then %w[0.99 9.99 49.99].map { |p| { "id" => "point-#{p}", "attributes" => { "customerPrice" => p } } }
    else raise "unexpected list #{path}"
    end
  end

  def get(path)
    case path
    when %r{/([^/]+)/inAppPurchaseAvailability} then { "data" => @purchases.fetch(Regexp.last_match(1))["availability"] }
    when %r{/([^/]+)/iapPriceSchedule}
      id = Regexp.last_match(1)
      { "data" => @purchases.fetch(id)["price"] && { "id" => id } }
    when %r{/inAppPurchasePriceSchedules/([^/]+)/manualPrices}
      price = @purchases.fetch(Regexp.last_match(1))["price"]
      { "included" => [{ "type" => "inAppPurchasePricePoints", "attributes" => { "customerPrice" => price } }] }
    when %r{/([^/]+)/appStoreReviewScreenshot} then { "data" => @purchases.fetch(Regexp.last_match(1))["screenshot"] }
    else raise "unexpected get #{path}"
    end
  end

  def post(path, body)
    @writes << "POST #{path}"
    data = body.fetch(:data)
    case path
    when "/v2/inAppPurchases" then create(data)
    when "/v1/inAppPurchaseLocalizations"
      owner(data)["localizations"] << { "id" => new_id, "attributes" => stringify(data[:attributes]) }
    when "/v1/inAppPurchaseAvailabilities" then owner(data, :inAppPurchase)["availability"] = { "id" => new_id }
    when "/v1/inAppPurchasePriceSchedules"
      point = body[:included][0].dig(:relationships, :inAppPurchasePricePoint, :data, :id)
      owner(data, :inAppPurchase)["price"] = point.delete_prefix("point-")
    when "/v1/inAppPurchaseAppStoreReviewScreenshots" then reserve(data)
    end
  end

  def patch(path, body)
    @writes << "PATCH #{path}"
    data = body.fetch(:data)
    all = @purchases.values.flat_map { |p| p["localizations"] + [p["screenshot"], p] }.compact
    all.find { |item| item["id"] == data[:id] }.fetch("attributes").merge!(stringify(data[:attributes]))
  end

  def delete(path)
    @writes << "DELETE #{path}"
    @purchases.each_value { |p| p["screenshot"] = nil if p["screenshot"] && path.end_with?(p["screenshot"]["id"]) }
  end

  def upload(_operation, _bytes)
    @writes << "UPLOAD"
  end

  private

  def new_id
    (@next_id += 1).to_s
  end

  def create(data)
    id = new_id
    attributes = stringify(data[:attributes]).merge("state" => "MISSING_METADATA")
    @purchases[id] = { "id" => id, "attributes" => attributes, "localizations" => [] }
    { "data" => { "id" => id } }
  end

  def reserve(data)
    screenshot = { "id" => new_id, "attributes" => { "uploadOperations" => [{}] } }
    owner(data)["screenshot"] = screenshot
    { "data" => screenshot }
  end

  def owner(data, relationship = :inAppPurchaseV2)
    @purchases.fetch(data.dig(:relationships, relationship, :data, :id))
  end

  def stringify(attributes)
    attributes.transform_keys(&:to_s)
  end
end

class StoreTipsTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir
    @catalog = { "review_note" => "Gear icon > Support Keep", "products" => [product("one", "0.99")] }
    save_catalog
    File.write(File.join(@root, "tip_review_screenshot.png"), "picture")
    @store = FakeTipStore.new
  end

  def teardown
    FileUtils.rm_rf(@root)
  end

  def test_dry_run_lists_everything_and_writes_nothing
    lines = sync(apply: false)

    assert_equal [
      "com.keep.one: create the purchase (Tip one)",
      "com.keep.one: add the en-US texts",
      "com.keep.one: make it available in every country",
      "com.keep.one: set the price to $0.99",
      "com.keep.one: add the review screenshot"
    ], lines
    assert_empty @store.writes
  end

  def test_second_sync_changes_nothing
    sync(apply: true)

    assert_empty sync(apply: false)
    assert_equal 1, @store.purchases.length
    assert_equal "CONSUMABLE", @store.purchases.values.first.dig("attributes", "inAppPurchaseType")
  end

  def test_changed_text_updates_in_place
    sync(apply: true)
    @catalog["products"][0]["localizations"]["en-US"]["name"] = "Tiny tip"
    save_catalog

    assert_equal ["com.keep.one: update the en-US texts"], sync(apply: true)
    assert_equal 1, @store.purchases.length
  end

  def test_screenshot_left_halfway_is_replaced
    sync(apply: true)
    @store.purchases.values.first["screenshot"]["attributes"].delete("sourceFileChecksum")

    assert_equal ["com.keep.one: replace the review screenshot"], sync(apply: true)
    assert_empty sync(apply: false)
  end

  def test_purchase_of_another_type_stops
    sync(apply: true)
    @store.purchases.values.first["attributes"]["inAppPurchaseType"] = "NON_CONSUMABLE"

    error = assert_raises(RuntimeError) { sync(apply: true) }
    assert_includes error.message, "NON_CONSUMABLE"
  end

  def test_unknown_price_stops
    @catalog["products"][0]["price_usd"] = "1.23"
    save_catalog

    error = assert_raises(RuntimeError) { sync(apply: true) }
    assert_includes error.message, "no $1.23 price point"
  end

  def test_purchase_app_store_connect_finds_incomplete_is_named
    sync(apply: true)

    assert_equal ["com.keep.one: App Store Connect still says Missing Metadata"],
                 StoreTips.new(client: @store, root: @root).incomplete(app_id: "1")
  end

  private

  def sync(apply:)
    StoreTips.new(client: @store, root: @root).sync(app_id: "1", app: :release, apply: apply)
  end

  def product(key, price)
    {
      "key" => key, "reference_name" => "Tip #{key}", "price_usd" => price,
      "product_ids" => { "release" => "com.keep.#{key}" },
      "localizations" => { "en-US" => { "name" => "Small tip", "description" => "A tip." } }
    }
  end

  def save_catalog
    File.write(File.join(@root, "in_app_purchases.yml"), YAML.dump(@catalog))
  end
end

class StoreListingTest < Minitest::Test
  # Answers from canned responses, matched by the end of the path before its query.
  class FakeListing
    def initialize(responses)
      @responses = responses
    end

    def list(path)
      @responses.fetch(path.split("?").first.split("/").last)
    end
    alias get list
  end

  CONTACT = { first_name: "Ann", last_name: "Doe", phone_number: "+1 555 0100", email_address: "a@example.com" }.freeze

  def setup
    @root = Dir.mktmpdir
    AppStoreMetadata::STORE_LOCALES.each do |locale|
      write("metadata/#{locale}/name.txt", "Keep\n")
      write("metadata/#{locale}/description.txt", "About\n")
    end
    write("metadata/copyright.txt", "2026 Someone\n")
    write("metadata/primary_category.txt", "FINANCE\n")
    write("metadata/secondary_category.txt", "PRODUCTIVITY\n")
    write("metadata/review_information/notes.txt", "Notes\n")
    write("age_rating.json", '{"gambling": false}')
  end

  def teardown
    FileUtils.rm_rf(@root)
  end

  def test_matching_listing_has_no_differences
    assert_empty differences(responses)
  end

  def test_value_an_upload_would_overwrite_is_shown
    remote = responses
    remote["appInfoLocalizations"][0]["attributes"]["name"] = "Old name"

    assert_equal ["en-US name: App Store Connect has \"Old name\""], differences(remote)
  end

  def test_privacy_url_is_compared_with_the_app_information
    write("metadata/fi/privacy_url.txt", "https://example.com/privacy/fi\n")

    assert_equal ["fi privacy_url: empty in App Store Connect"], differences(responses)
  end

  def test_missing_locale_and_category_are_reported
    remote = responses
    remote["appStoreVersionLocalizations"].pop
    remote["appInfos"][0]["relationships"]["primaryCategory"]["data"] = nil

    assert_equal ["hu description: empty in App Store Connect", "primary category: empty in App Store Connect"],
                 differences(remote)
  end

  def test_review_contact_values_are_never_printed
    remote = responses
    remote["appStoreReviewDetail"]["data"]["attributes"]["contactPhone"] = "+1 555 0199"

    assert_equal ["review contact contactPhone: differs from KEEP_REVIEW_PHONE"], differences(remote)
  end

  def test_version_that_cannot_be_edited_stops
    remote = responses
    remote["appStoreVersions"][0]["attributes"]["appStoreState"] = "IN_REVIEW"

    error = assert_raises(RuntimeError) { differences(remote) }
    assert_includes error.message, "No editable version"
  end

  def test_upload_never_submits_or_sends_a_build_or_screenshots
    options = StoreListing.deliver_options(root: @root, app_identifier: "com.keep", contact: CONTACT)

    assert_equal false, options[:submit_for_review]
    assert_equal true, options[:skip_binary_upload]
    assert_equal true, options[:skip_screenshots]
    assert_equal true, options[:skip_app_version_update]
  end

  def test_unset_contact_variables_are_named
    env = { "KEEP_REVIEW_FIRST_NAME" => "Ann", "KEEP_REVIEW_PHONE" => " " }

    assert_equal %w[KEEP_REVIEW_LAST_NAME KEEP_REVIEW_PHONE KEEP_REVIEW_EMAIL],
                 StoreListing.missing_contact_variables(env)
  end

  private

  def differences(remote)
    StoreListing.differences(client: FakeListing.new(remote), app_id: "1", root: @root, contact: CONTACT)
  end

  def write(path, text)
    full = File.join(@root, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.write(full, text)
  end

  def responses
    localizations = lambda do |attribute, value|
      AppStoreMetadata::STORE_LOCALES.map { |locale| { "attributes" => { "locale" => locale, attribute => value } } }
    end
    state = { "appStoreState" => "PREPARE_FOR_SUBMISSION" }
    {
      "appStoreVersions" => [{ "id" => "v", "attributes" => state.merge("copyright" => "2026 Someone") }],
      "appInfos" => [{
        "id" => "i", "attributes" => state.dup,
        "relationships" => {
          "primaryCategory" => { "data" => { "id" => "FINANCE" } },
          "secondaryCategory" => { "data" => { "id" => "PRODUCTIVITY" } }
        }
      }],
      "appInfoLocalizations" => localizations.call("name", "Keep"),
      "appStoreVersionLocalizations" => localizations.call("description", "About"),
      "ageRatingDeclaration" => { "data" => { "attributes" => { "gambling" => false } } },
      "appStoreReviewDetail" => { "data" => { "attributes" => {
        "notes" => "Notes", "contactFirstName" => "Ann", "contactLastName" => "Doe",
        "contactPhone" => "+1 555 0100", "contactEmail" => "a@example.com"
      } } }
    }
  end
end
