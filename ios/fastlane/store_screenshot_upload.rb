# frozen_string_literal: true

# Upload of the App Store screenshots in fastlane/screenshots/<locale>/ (KEEP-037, ADR 0065): what
# `upload_screenshots` hands to deliver, and what App Store Connect holds (the dry run and the read-back).

module StoreScreenshotUpload
  # Screenshots per locale and display type: seven boards, at 6.3" and 6.9".
  PER_SIZE = 7
  SIZES = 2

  class << self
    # Screenshots only: no metadata, no binary, no new version and never a submission. Replaces the screenshots
    # of every locale in `screenshots_path`; locales without a folder there keep theirs.
    def deliver_options(screenshots_path:, app_identifier:)
      {
        app_identifier: app_identifier,
        screenshots_path: screenshots_path,
        overwrite_screenshots: true,
        skip_screenshots: false,
        skip_metadata: true,
        skip_binary_upload: true,
        skip_app_version_update: true,
        submit_for_review: false,
        automatic_release: false,
        run_precheck_before_submit: false,
        # No HTML preview to confirm: the dry run lists what App Store Connect holds.
        force: true
      }
    end

    # { locale => { display type => screenshot count } } for an App Store version.
    def remote(client, version_id)
      client.list("/v1/appStoreVersions/#{version_id}/appStoreVersionLocalizations").to_h do |localization|
        sets = client.list("/v1/appStoreVersionLocalizations/#{localization['id']}/appScreenshotSets")
        counts = sets.to_h do |set|
          [set.dig("attributes", "screenshotDisplayType"), client.list("/v1/appScreenshotSets/#{set['id']}/appScreenshots").length]
        end
        [localization.dig("attributes", "locale"), counts.reject { |_, count| count.zero? }]
      end
    end

    # deliver uploads in parallel, so a set's order is the order the uploads finished. Puts every screenshot set of
    # the version in file-name order (01_…, 02_…). Returns one line per set it reordered.
    def reorder(client, version_id)
      client.list("/v1/appStoreVersions/#{version_id}/appStoreVersionLocalizations").flat_map do |localization|
        client.list("/v1/appStoreVersionLocalizations/#{localization['id']}/appScreenshotSets").filter_map do |set|
          shots = client.list("/v1/appScreenshotSets/#{set['id']}/appScreenshots")
          sorted = shots.sort_by { |shot| shot.dig("attributes", "fileName").to_s }
          next if sorted.map { |shot| shot["id"] } == shots.map { |shot| shot["id"] }

          client.patch("/v1/appScreenshotSets/#{set['id']}/relationships/appScreenshots",
                       { data: sorted.map { |shot| { type: "appScreenshots", id: shot["id"] } } })
          "#{localization.dig('attributes', 'locale')} #{set.dig('attributes', 'screenshotDisplayType')}"
        end
      end
    end

    # Sets whose screenshots aren't in file-name order.
    def out_of_order(client, version_id)
      client.list("/v1/appStoreVersions/#{version_id}/appStoreVersionLocalizations").flat_map do |localization|
        client.list("/v1/appStoreVersionLocalizations/#{localization['id']}/appScreenshotSets").filter_map do |set|
          names = client.list("/v1/appScreenshotSets/#{set['id']}/appScreenshots").map { |shot| shot.dig("attributes", "fileName").to_s }
          "#{localization.dig('attributes', 'locale')} #{set.dig('attributes', 'screenshotDisplayType')}: #{names.join(', ')}" if names != names.sort
        end
      end
    end

    # One line per locale, for the dry run and the result.
    def summary(remote, locales)
      (locales | remote.keys).sort.map do |locale|
        counts = remote[locale]
        next "#{locale}: no localization in App Store Connect" if counts.nil?
        next "#{locale}: no screenshots" if counts.empty?

        "#{locale}: " + counts.sort.map { |type, count| "#{type} #{count}" }.join(", ")
      end
    end

    # Locales whose screenshots in App Store Connect aren't the full set. Empty means the upload is complete.
    def problems(remote, locales)
      locales.filter_map do |locale|
        counts = remote[locale]
        next "#{locale}: no localization in App Store Connect" if counts.nil?
        next if counts.length == SIZES && counts.values.all?(PER_SIZE)

        "#{locale}: expected #{PER_SIZE} screenshots in each of #{SIZES} sizes, found #{counts.empty? ? 'none' : counts.sort.to_h}"
      end
    end
  end
end
