# frozen_string_literal: true

# The App Store listing as tracked in fastlane/: metadata/ (deliver's layout), age_rating.json and
# in_app_purchases.yml. `problems` checks it offline, before anything is sent to App Store Connect.

require "json"
require "yaml"

module AppStoreMetadata
  # The app's languages that App Store Connect offers (Serbian is not one of them).
  STORE_LOCALES = %w[
    en-US en-GB pt-BR pt-PT ru de-DE es-ES fr-FR it nl-NL sv no da fi pl cs sk uk ro hu
  ].freeze

  # Apple's limits per listing field: characters, except keywords, which are limited in bytes.
  TEXT_LIMITS = {
    "name" => 30,
    "subtitle" => 30,
    "keywords" => 100,
    "promotional_text" => 170,
    "description" => 4000
  }.freeze
  BYTE_LIMITED_FIELDS = ["keywords"].freeze

  APP_FILES = %w[copyright.txt primary_category.txt secondary_category.txt].freeze
  REVIEW_DIR = "review_information"
  REVIEW_NOTES_BYTES = 4000
  # The privacy policy in the locale's language (App Information, KEEP-161): every locale needs one.
  PRIVACY_URL_FILE = "privacy_url.txt"
  # Optional until the landing page is live (KEEP-181); checked when present.
  URL_FILES = [PRIVACY_URL_FILE, "support_url.txt", "marketing_url.txt"].freeze
  PLACEHOLDER_HOST = "example.invalid"

  # Shown to App Review only; one picture serves the three tips.
  REVIEW_SCREENSHOT = "tip_review_screenshot.png"
  IAP_NAME_LIMIT = 30
  IAP_DESCRIPTION_LIMIT = 45

  # App Store Connect's age rating questions. The app has none of this content.
  AGE_RATING_FREQUENCIES = %w[
    alcoholTobaccoOrDrugUseOrReferences contests gamblingSimulated gunsOrOtherWeapons horrorOrFearThemes
    matureOrSuggestiveThemes medicalOrTreatmentInformation profanityOrCrudeHumor sexualContentGraphicAndNudity
    sexualContentOrNudity violenceCartoonOrFantasy violenceRealistic violenceRealisticProlongedGraphicOrSadistic
  ].freeze
  AGE_RATING_FLAGS = %w[
    advertising ageAssurance datingAndRelationships gambling healthOrWellnessTopics lootBox messagingAndChat
    parentalControls sharedLocation socialMedia socialMediaAgeRestricted unrestrictedWebAccess userGeneratedContent
  ].freeze

  class << self
    def expected_age_rating
      AGE_RATING_FREQUENCIES.to_h { |key| [key, "NONE"] }.merge(AGE_RATING_FLAGS.to_h { |key| [key, false] })
    end

    # Every problem found in the listing under `root` (the fastlane folder), as readable lines.
    def problems(root)
      metadata = File.join(root, "metadata")
      locale_problems(metadata) +
        app_problems(metadata) +
        url_problems(metadata) +
        age_rating_problems(File.join(root, "age_rating.json")) +
        purchase_problems(File.join(root, "in_app_purchases.yml")) +
        screenshot_problems(File.join(root, REVIEW_SCREENSHOT))
    end

    private

    # The file's text without its final newline, or "" when there is no file.
    def read(path)
      File.exist?(path) ? File.read(path, encoding: "UTF-8").chomp : ""
    end

    def locale_problems(metadata)
      folders = Dir.glob("*", base: metadata).select { |name| File.directory?(File.join(metadata, name)) }
      unknown = (folders - STORE_LOCALES - [REVIEW_DIR]).sort.map do |name|
        "metadata/#{name} is not one of the store locales"
      end
      unknown + STORE_LOCALES.flat_map do |locale|
        TEXT_LIMITS.filter_map do |field, limit|
          text_problem("metadata/#{locale}/#{field}.txt", read(File.join(metadata, locale, "#{field}.txt")),
                       limit, bytes: BYTE_LIMITED_FIELDS.include?(field))
        end
      end
    end

    def text_problem(label, text, limit, bytes: false)
      return "#{label} is missing or empty" if text.strip.empty?

      length = bytes ? text.bytesize : text.length
      "#{label} has #{length} #{bytes ? 'bytes' : 'characters'}, the limit is #{limit}" if length > limit
    end

    def app_problems(metadata)
      missing = APP_FILES.select { |file| read(File.join(metadata, file)).strip.empty? }
                         .map { |file| "metadata/#{file} is missing or empty" }
      notes = text_problem("metadata/#{REVIEW_DIR}/notes.txt", read(File.join(metadata, REVIEW_DIR, "notes.txt")),
                           REVIEW_NOTES_BYTES, bytes: true)
      # deliver would also read the review contact from this folder; it is personal data (KEEP-158).
      personal = (Dir.glob("*", base: File.join(metadata, REVIEW_DIR)) - ["notes.txt"]).sort.map do |file|
        "metadata/#{REVIEW_DIR}/#{file} must not be tracked: only notes.txt belongs there"
      end
      missing + [notes].compact + personal
    end

    def url_problems(metadata)
      missing = STORE_LOCALES.reject { |locale| File.exist?(File.join(metadata, locale, PRIVACY_URL_FILE)) }
                             .map { |locale| "metadata/#{locale}/#{PRIVACY_URL_FILE} is missing" }
      missing + Dir.glob("*/{#{URL_FILES.join(',')}}", base: metadata).sort.filter_map do |path|
        url = read(File.join(metadata, path))
        next if url.start_with?("https://") && !url.include?(PLACEHOLDER_HOST)

        "metadata/#{path} must be a real https URL"
      end
    end

    def age_rating_problems(path)
      return ["age_rating.json is missing"] unless File.exist?(path)

      answers = JSON.parse(File.read(path))
      expected_age_rating.reject { |key, value| answers[key] == value }
                         .map { |key, value| "age_rating.json: #{key} should be #{value.inspect}" }
    end

    def screenshot_problems(path)
      File.exist?(path) ? [] : ["#{REVIEW_SCREENSHOT} is missing"]
    end

    def purchase_problems(path)
      return ["in_app_purchases.yml is missing"] unless File.exist?(path)

      purchases = YAML.safe_load(File.read(path, encoding: "UTF-8"))
      purchases.fetch("products").flat_map do |product|
        STORE_LOCALES.flat_map { |locale| localization_problems(product, locale) }
      end
    end

    def localization_problems(product, locale)
      label = "in_app_purchases.yml: #{product['key']}"
      texts = product.fetch("localizations")[locale]
      return ["#{label} has no #{locale} localization"] unless texts

      [
        text_problem("#{label} #{locale} name", texts["name"].to_s, IAP_NAME_LIMIT),
        text_problem("#{label} #{locale} description", texts["description"].to_s, IAP_DESCRIPTION_LIMIT)
      ].compact
    end
  end
end
