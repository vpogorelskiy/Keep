# frozen_string_literal: true

# The Release app's listing: what `upload_metadata` hands to deliver, and how App Store Connect differs from
# the files (the dry run and `verify_metadata`). ADR 0061.

require "json"
require_relative "app_store_metadata"

module StoreListing
  # Versions App Store Connect still lets us edit.
  EDITABLE_STATES = %w[
    PREPARE_FOR_SUBMISSION DEVELOPER_REJECTED REJECTED METADATA_REJECTED INVALID_BINARY
  ].freeze

  # Personal data: read from the environment, never tracked and never printed (KEEP-158).
  REVIEW_CONTACT_VARIABLES = {
    first_name: "KEEP_REVIEW_FIRST_NAME",
    last_name: "KEEP_REVIEW_LAST_NAME",
    phone_number: "KEEP_REVIEW_PHONE",
    email_address: "KEEP_REVIEW_EMAIL"
  }.freeze
  REVIEW_CONTACT_ATTRIBUTES = {
    first_name: "contactFirstName",
    last_name: "contactLastName",
    phone_number: "contactPhone",
    email_address: "contactEmail"
  }.freeze

  # Listing file => App Store Connect attribute.
  APP_INFO_FIELDS = { "name" => "name", "subtitle" => "subtitle", "privacy_url" => "privacyPolicyUrl" }.freeze
  VERSION_FIELDS = {
    "description" => "description",
    "keywords" => "keywords",
    "promotional_text" => "promotionalText",
    "support_url" => "supportUrl",
    "marketing_url" => "marketingUrl"
  }.freeze

  class << self
    def missing_contact_variables(env)
      REVIEW_CONTACT_VARIABLES.values.select { |name| env[name].to_s.strip.empty? }
    end

    def review_contact(env)
      REVIEW_CONTACT_VARIABLES.transform_values { |name| env[name].to_s.strip }
    end

    # Metadata only: no binary, no screenshots, no new version and never a submission.
    def deliver_options(root:, app_identifier:, contact:)
      {
        app_identifier: app_identifier,
        metadata_path: File.join(root, "metadata"),
        app_rating_config_path: File.join(root, "age_rating.json"),
        app_review_information: contact,
        skip_binary_upload: true,
        skip_screenshots: true,
        skip_app_version_update: true,
        submit_for_review: false,
        run_precheck_before_submit: false,
        # No HTML preview to confirm: the dry run shows the differences.
        force: true
      }
    end

    # The version and app info a metadata upload would change. Raises when none can be edited.
    def editable(client, app_id)
      versions = client.list("/v1/apps/#{app_id}/appStoreVersions?filter[platform]=IOS")
      version = versions.find { |item| EDITABLE_STATES.include?(item.dig("attributes", "appStoreState")) }
      infos = client.list("/v1/apps/#{app_id}/appInfos?include=primaryCategory,secondaryCategory")
      info = infos.find { |item| EDITABLE_STATES.include?(item.dig("attributes", "appStoreState")) }
      unless version && info
        states = versions.map { |item| item.dig("attributes", "appStoreState") }.join(", ")
        raise "No editable version in App Store Connect (versions: #{states}). Nothing was changed."
      end

      [version, info]
    end

    # One line per value in App Store Connect that differs from the files. Empty means they match.
    # `contact` is nil when the contact variables aren't set; it then isn't compared.
    def differences(client:, app_id:, root:, contact:)
      version, info = editable(client, app_id)
      metadata = File.join(root, "metadata")
      localized(client.list("/v1/appInfos/#{info['id']}/appInfoLocalizations?limit=50"), metadata, APP_INFO_FIELDS) +
        localized(client.list("/v1/appStoreVersions/#{version['id']}/appStoreVersionLocalizations?limit=50"),
                  metadata, VERSION_FIELDS) +
        app_wide(version, info, metadata) +
        age_rating(client, info, File.join(root, "age_rating.json")) +
        review(client, version, metadata, contact)
    end

    private

    def read(path)
      File.exist?(path) ? File.read(path, encoding: "UTF-8").strip : ""
    end

    def localized(remote, metadata, fields)
      by_locale = remote.to_h { |item| [item.dig("attributes", "locale"), item["attributes"]] }
      extra = (by_locale.keys - AppStoreMetadata::STORE_LOCALES).map do |locale|
        "#{locale}: in App Store Connect but not in the repo"
      end
      extra + AppStoreMetadata::STORE_LOCALES.flat_map do |locale|
        fields.filter_map do |file, attribute|
          expected = read(File.join(metadata, locale, "#{file}.txt"))
          next if expected.empty?

          difference("#{locale} #{file}", by_locale.dig(locale, attribute), expected)
        end
      end
    end

    # Shows what an upload would overwrite.
    def difference(label, actual, expected)
      actual = actual.to_s.strip
      return if actual == expected
      return "#{label}: empty in App Store Connect" if actual.empty?

      "#{label}: App Store Connect has #{actual.inspect}"
    end

    def app_wide(version, info, metadata)
      [
        difference("copyright", version.dig("attributes", "copyright"), read(File.join(metadata, "copyright.txt"))),
        difference("primary category", info.dig("relationships", "primaryCategory", "data", "id"),
                   read(File.join(metadata, "primary_category.txt"))),
        difference("secondary category", info.dig("relationships", "secondaryCategory", "data", "id"),
                   read(File.join(metadata, "secondary_category.txt")))
      ].compact
    end

    def age_rating(client, info, path)
      actual = client.get("/v1/appInfos/#{info['id']}/ageRatingDeclaration")&.dig("data", "attributes") || {}
      JSON.parse(File.read(path)).reject { |key, value| actual[key] == value }
          .map { |key, value| "age rating #{key}: #{actual[key].inspect}, should be #{value.inspect}" }
    end

    def review(client, version, metadata, contact)
      detail = client.get("/v1/appStoreVersions/#{version['id']}/appStoreReviewDetail")&.dig("data", "attributes") || {}
      lines = [difference("review notes", detail["notes"], read(File.join(metadata, "review_information", "notes.txt")))]
      # Names the field only: the values are personal data.
      REVIEW_CONTACT_ATTRIBUTES.each do |key, attribute|
        actual = detail[attribute].to_s
        if actual.empty?
          lines << "review contact #{attribute}: empty in App Store Connect"
        elsif contact && actual != contact[key]
          lines << "review contact #{attribute}: differs from #{REVIEW_CONTACT_VARIABLES[key]}"
        end
      end
      lines.compact
    end
  end
end
