# frozen_string_literal: true

# Tests of fastlane/app_store_metadata.rb, the offline check of the App Store listing files.
# Run from ios/: ruby fastlane/test/app_store_metadata_test.rb

require "minitest/autorun"
require "fileutils"
require "tmpdir"
require_relative "../app_store_metadata"

class AppStoreMetadataTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir
    write_complete_listing
  end

  def teardown
    FileUtils.rm_rf(@root)
  end

  def test_complete_listing_has_no_problems
    assert_empty problems
  end

  def test_missing_locale_file_is_reported
    FileUtils.rm(File.join(@root, "metadata", "de-DE", "subtitle.txt"))

    assert_equal ["metadata/de-DE/subtitle.txt is missing or empty"], problems
  end

  def test_text_over_its_character_limit_is_reported
    write("metadata/ru/subtitle.txt", "я" * 31)

    assert_equal ["metadata/ru/subtitle.txt has 31 characters, the limit is 30"], problems
  end

  def test_trailing_newline_does_not_count
    write("metadata/ru/subtitle.txt", "#{'я' * 30}\n")

    assert_empty problems
  end

  def test_keywords_are_limited_in_bytes
    write("metadata/uk/keywords.txt", "я" * 51)

    assert_equal ["metadata/uk/keywords.txt has 102 bytes, the limit is 100"], problems
  end

  def test_unknown_locale_folder_is_reported
    write("metadata/de/name.txt", "Keep")

    assert_equal ["metadata/de is not one of the store locales"], problems
  end

  def test_review_contact_files_are_rejected
    write("metadata/review_information/phone_number.txt", "+1 555 0100")

    assert_equal ["metadata/review_information/phone_number.txt must not be tracked: only notes.txt belongs there"],
                 problems
  end

  def test_placeholder_url_is_reported
    write("metadata/en-US/support_url.txt", "https://example.invalid/support")

    assert_equal ["metadata/en-US/support_url.txt must be a real https URL"], problems
  end

  def test_missing_privacy_url_is_reported
    FileUtils.rm(File.join(@root, "metadata", "sk", "privacy_url.txt"))

    assert_equal ["metadata/sk/privacy_url.txt is missing"], problems
  end

  # Each store locale links the policy the app opens (AppLinks), in the locale's language: the store's
  # `no` is Norwegian Bokmål (`nb`), and a country-specific locale uses its language's file unless there's one
  # for the country (en-GB, pt-BR).
  def test_tracked_privacy_urls_are_the_apps_policy_in_the_locales_language
    ios = File.expand_path("../..", __dir__)
    app_links = File.read(File.join(ios, "..", "shared/Packages/Core/Assets/Sources/Assets/AppLinks.swift"))
    prefix = app_links[/privacyPolicyPrefix = "([^"]+)"/, 1]
    suffix = app_links[/privacyPolicySuffix = "([^"]+)"/, 1]
    legal = File.join(ios, "..", "docs", "legal")

    AppStoreMetadata::STORE_LOCALES.each do |locale|
      url = File.read(File.join(ios, "fastlane", "metadata", locale, "privacy_url.txt")).strip
      tag = url.delete_prefix(prefix).delete_suffix(suffix)
      expected = File.exist?(File.join(legal, "privacy-policy.#{locale}.md")) ? locale : locale.split("-").first
      expected = "nb" if expected == "no"

      assert_equal "#{prefix}#{expected}#{suffix}", url, locale
      assert File.exist?(File.join(legal, "privacy-policy.#{tag}.md")), "#{locale}: no docs/legal file for #{tag}"
    end
  end

  def test_age_rating_answer_other_than_none_is_reported
    rating = JSON.parse(File.read(File.join(@root, "age_rating.json")))
    write("age_rating.json", JSON.generate(rating.merge("gambling" => true).tap { |r| r.delete("contests") }))

    assert_equal ["age_rating.json: contests should be \"NONE\"", "age_rating.json: gambling should be false"],
                 problems.sort
  end

  def test_tip_without_a_locale_is_reported
    purchases = purchases_fixture
    purchases["products"][0]["localizations"].delete("fi")
    write("in_app_purchases.yml", YAML.dump(purchases))

    assert_equal ["in_app_purchases.yml: one has no fi localization"], problems
  end

  def test_tip_description_over_the_limit_is_reported
    purchases = purchases_fixture
    purchases["products"][0]["localizations"]["fi"]["description"] = "a" * 46
    write("in_app_purchases.yml", YAML.dump(purchases))

    assert_equal ["in_app_purchases.yml: one fi description has 46 characters, the limit is 45"], problems
  end

  def test_missing_review_screenshot_is_reported
    FileUtils.rm(File.join(@root, AppStoreMetadata::REVIEW_SCREENSHOT))

    assert_equal ["tip_review_screenshot.png is missing"], problems
  end

  # The repo's product IDs must be the ones the app asks StoreKit for: the configuration's prefix
  # (Config/*.xcconfig) and the tier.
  def test_tracked_product_ids_match_the_app
    ios = File.expand_path("../..", __dir__)
    swift = File.read(File.join(
      ios, "Packages/Services/Monetization/Sources/MonetizationApi/DonationProductId.swift"
    ))
    tiers = swift.scan(/^\s*case \w+ = "(\d+)"/).flatten
    prefixes = %w[Release Beta].to_h do |configuration|
      xcconfig = File.read(File.join(ios, "Config", "#{configuration}.xcconfig"))
      [configuration.downcase, xcconfig[/^KEEP_TIP_PRODUCT_PREFIX[ \t]*=[ \t]*(\S+)/, 1]]
    end
    products = YAML.safe_load(File.read(File.join(ios, "fastlane", "in_app_purchases.yml"))).fetch("products")

    prefixes.each do |app, prefix|
      assert_equal tiers.map { |tier| "#{prefix}.#{tier}" },
                   products.map { |product| product.fetch("product_ids").fetch(app) }
    end
  end

  private

  def problems
    AppStoreMetadata.problems(@root)
  end

  def write(path, text)
    full = File.join(@root, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.write(full, text)
  end

  def write_complete_listing
    AppStoreMetadata::STORE_LOCALES.each do |locale|
      AppStoreMetadata::TEXT_LIMITS.each_key { |field| write("metadata/#{locale}/#{field}.txt", "Text") }
      write("metadata/#{locale}/privacy_url.txt", "https://example.com/privacy/#{locale}")
    end
    AppStoreMetadata::APP_FILES.each { |file| write("metadata/#{file}", "Text") }
    write("metadata/review_information/notes.txt", "Notes")
    write("age_rating.json", JSON.generate(AppStoreMetadata.expected_age_rating))
    write("in_app_purchases.yml", YAML.dump(purchases_fixture))
    write(AppStoreMetadata::REVIEW_SCREENSHOT, "png")
  end

  def purchases_fixture
    localizations = AppStoreMetadata::STORE_LOCALES.to_h do |locale|
      [locale, { "name" => "Tip", "description" => "A tip." }]
    end
    { "review_note" => "Note", "products" => [{ "key" => "one", "localizations" => localizations }] }
  end
end
