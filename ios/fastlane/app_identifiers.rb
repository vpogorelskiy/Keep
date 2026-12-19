# frozen_string_literal: true

# The bundle identifier of the app in `configuration`, read from its xcconfig so it's written once
# (ADR 0060). A plain file read: the Fastfile and the Appfile need it when they load, long before an
# `xcodebuild -showBuildSettings` would be worth its time.
def keep_bundle_identifier(configuration)
  path = File.expand_path("../Config/#{configuration}.xcconfig", __dir__)
  value = File.read(path)[/^PRODUCT_BUNDLE_IDENTIFIER[ \t]*=[ \t]*([A-Za-z0-9.-]+)[ \t]*$/, 1]
  raise "No PRODUCT_BUNDLE_IDENTIFIER in #{path}" unless value

  value
end
