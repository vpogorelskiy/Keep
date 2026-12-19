# frozen_string_literal: true

# Tests of fastlane/store_screenshot_upload.rb against an in-memory App Store Connect.
# Run from ios/: ruby fastlane/test/store_screenshot_upload_test.rb

require "minitest/autorun"
require_relative "../store_screenshot_upload"

# Localizations with screenshot sets: { locale => { display type => count } }.
class FakeScreenshotStore
  def initialize(holdings)
    @holdings = holdings
  end

  def list(path)
    case path
    when %r{/v1/appStoreVersions/v/appStoreVersionLocalizations}
      @holdings.keys.map { |locale| { "id" => "loc-#{locale}", "attributes" => { "locale" => locale } } }
    when %r{/v1/appStoreVersionLocalizations/loc-(.+)/appScreenshotSets}
      @holdings.fetch(Regexp.last_match(1)).keys.map do |type|
        { "id" => "#{Regexp.last_match(1)}|#{type}", "attributes" => { "screenshotDisplayType" => type } }
      end
    when %r{/v1/appScreenshotSets/(.+)\|(.+)/appScreenshots}
      Array.new(@holdings.fetch(Regexp.last_match(1)).fetch(Regexp.last_match(2))) { |i| { "id" => i.to_s } }
    else raise "unexpected list #{path}"
    end
  end
end

# One localization with one set whose screenshots are in upload order; records the order patches.
class FakeOrderStore
  attr_reader :patches

  def initialize(names)
    @shots = names.each_with_index.map { |name, i| { "id" => "s#{i}", "attributes" => { "fileName" => name } } }
    @patches = []
  end

  def list(path)
    case path
    when %r{/appStoreVersionLocalizations$} then [{ "id" => "l", "attributes" => { "locale" => "en-US" } }]
    when %r{/appScreenshotSets$} then [{ "id" => "set", "attributes" => { "screenshotDisplayType" => "APP_IPHONE_67" } }]
    when %r{/appScreenshotSets/set/appScreenshots} then @shots
    else raise "unexpected list #{path}"
    end
  end

  def patch(path, body)
    @patches << [path, body]
    ids = body[:data].map { |item| item[:id] }
    @shots = ids.map { |id| @shots.find { |shot| shot["id"] == id } }
  end
end

class StoreScreenshotUploadTest < Minitest::Test
  def test_reorder_puts_a_set_in_file_name_order_once
    store = FakeOrderStore.new(%w[02_b.png 01_a.png 03_c.png])

    assert_equal ["en-US APP_IPHONE_67"], StoreScreenshotUpload.reorder(store, "v")
    assert_equal "/v1/appScreenshotSets/set/relationships/appScreenshots", store.patches.first[0]
    assert_equal %w[s1 s0 s2], store.patches.first[1][:data].map { |item| item[:id] }
    assert_empty StoreScreenshotUpload.out_of_order(store, "v")
    assert_empty StoreScreenshotUpload.reorder(store, "v")
    assert_equal 1, store.patches.length
  end

  def test_out_of_order_names_the_set
    store = FakeOrderStore.new(%w[02_b.png 01_a.png])

    assert_equal ["en-US APP_IPHONE_67: 02_b.png, 01_a.png"], StoreScreenshotUpload.out_of_order(store, "v")
  end

  FULL = { "APP_IPHONE_61" => 7, "APP_IPHONE_67" => 7 }.freeze

  def test_deliver_options_upload_only_screenshots_and_never_submit
    options = StoreScreenshotUpload.deliver_options(screenshots_path: "/s", app_identifier: "app")

    assert_equal "/s", options[:screenshots_path]
    assert options[:overwrite_screenshots]
    refute options[:skip_screenshots]
    assert options[:skip_metadata]
    assert options[:skip_binary_upload]
    assert options[:skip_app_version_update]
    refute options[:submit_for_review]
    refute options[:automatic_release]
  end

  def test_remote_counts_screenshots_per_locale_and_type_and_drops_empty_sets
    store = FakeScreenshotStore.new("en-US" => FULL, "de-DE" => { "APP_IPHONE_67" => 0 })

    remote = StoreScreenshotUpload.remote(store, "v")

    assert_equal({ "en-US" => FULL, "de-DE" => {} }, remote)
  end

  def test_problems_is_empty_only_for_seven_screenshots_in_two_sizes
    remote = { "en-US" => FULL, "de-DE" => {}, "fr-FR" => { "APP_IPHONE_67" => 7 }, "it" => FULL.merge("APP_IPHONE_67" => 6) }

    problems = StoreScreenshotUpload.problems(remote, %w[en-US de-DE fr-FR it ru])

    assert_equal 4, problems.length
    assert(problems.none? { |line| line.start_with?("en-US") })
    assert(problems.any? { |line| line.start_with?("ru: no localization") })
    assert(problems.any? { |line| line.start_with?("de-DE:") && line.include?("none") })
  end

  def test_summary_lists_every_local_and_remote_locale
    lines = StoreScreenshotUpload.summary({ "en-US" => FULL, "sv" => {} }, %w[en-US ru])

    assert_equal ["en-US: APP_IPHONE_61 7, APP_IPHONE_67 7", "ru: no localization in App Store Connect", "sv: no screenshots"], lines
  end
end
