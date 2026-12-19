# App Store screenshots (KEEP-037): capture the store screens per language, compose the final images, check them.
# The lane `store_screenshots` in the Fastfile calls `make_store_screenshots`. Nothing here uploads.
#
# 1. scripts/store_screenshots/make_fixtures.py writes each language's fixtures and test values.
# 2. AppStoreScreenshotTests runs once per language on the worktree's iPhone 17 (6.3"), light, plus a dark
#    Transactions capture for the two-phone screenshot.
# 3. scripts/store_screenshots/compose.swift draws the Penpot layout around the captures at 6.9" and 6.3".
# 4. The output is checked: count, pixel sizes, no alpha channel.

require "fileutils"
require "json"
require "open3"

STORE_SCREENSHOT_SCRIPTS = File.expand_path("../scripts/store_screenshots", __dir__)
STORE_SCREENSHOT_LANGUAGES_FILE = File.join(STORE_SCREENSHOT_SCRIPTS, "languages.json")
# deliver's default folder: <locale>/<files>. Git-ignored.
STORE_SCREENSHOTS_OUTPUT_DIR = File.expand_path("screenshots", __dir__)
STORE_SCREENSHOTS_WORK_DIR = File.expand_path("test_output/store_screenshots", __dir__)
STORE_SCREENSHOT_SUITE = "KeepUITests/AppStoreScreenshotTests"
# What the iPhone 17 simulator captures; the composer scales it into both store sizes.
STORE_CAPTURE_SIZE = [1206, 2622].freeze
STORE_SCREENSHOT_SIZES = [[1320, 2868], [1206, 2622]].freeze
STORE_SCREENSHOT_BOARDS = 7
# The dark capture only the two-phone screenshot uses.
STORE_DARK_TESTS = ["test_transactions"].freeze

def store_screenshot_locales(option)
  all = JSON.parse(File.read(STORE_SCREENSHOT_LANGUAGES_FILE)).fetch("languages").keys
  requested = option.to_s.split(",").map(&:strip).reject(&:empty?)
  return all if requested.empty?

  unknown = requested - all
  FastlaneCore::UI.user_error!("Unknown store language(s): #{unknown.join(', ')}. Known: #{all.join(', ')}") unless unknown.empty?
  requested
end

def make_store_screenshots(options)
  locales = store_screenshot_locales(options[:languages])
  data_dir = File.join(STORE_SCREENSHOTS_WORK_DIR, "data")
  captures_dir = File.join(STORE_SCREENSHOTS_WORK_DIR, "captures")
  unless options[:capture].to_s == "false"
    sh("python3", "-I", File.join(STORE_SCREENSHOT_SCRIPTS, "make_fixtures.py"), data_dir, *locales)
    capture_store_screens(locales, data_dir, captures_dir, options)
  end
  check_store_captures(locales, captures_dir)
  # The Penpot export (ios-store-screenshots-penpot) writes here too, under other names: replace, don't mix.
  locales.each { |locale| FileUtils.rm_f(Dir.glob(File.join(STORE_SCREENSHOTS_OUTPUT_DIR, locale, "*.png"))) }
  sh("xcrun", "swift", File.join(STORE_SCREENSHOT_SCRIPTS, "compose.swift"), captures_dir, STORE_SCREENSHOTS_OUTPUT_DIR, *locales)
  check_store_screenshots(locales)
  FastlaneCore::UI.success("#{locales.count * STORE_SCREENSHOT_BOARDS * STORE_SCREENSHOT_SIZES.count} screenshots in #{STORE_SCREENSHOTS_OUTPUT_DIR}")
end

# Every language runs even when one fails; the lane fails afterwards, naming them all.
def capture_store_screens(locales, data_dir, captures_dir, options)
  simulator = worktree_simulator(options)
  override_status_bar(simulator[:udid])
  built = false
  failures = []
  locales.each do |locale|
    output = File.join(captures_dir, locale)
    FileUtils.rm_rf(output)
    [["light", nil], ["dark", STORE_DARK_TESTS]].each do |mode, tests|
      sh("xcrun simctl ui '#{simulator[:udid]}' appearance #{mode}", log: false)
      ENV["TEST_RUNNER_SCREENSHOT_OUTPUT_DIR"] = output
      ENV["TEST_RUNNER_SCREENSHOT_APPEARANCE"] = mode
      ENV["TEST_RUNNER_STORE_SCREENSHOT_VALUES"] = File.join(data_dir, locale, "values.json")
      begin
        run_ui_tests(
          only_testing: tests ? tests.map { |test| "#{STORE_SCREENSHOT_SUITE}/#{test}" } : [STORE_SCREENSHOT_SUITE],
          output_subdirectory: File.join("store_screenshots", "runs", locale, mode),
          testplan: "Screenshots",
          simulator: simulator,
          test_without_building: built
        )
        built = true
      rescue => e
        failures << "#{locale} (#{mode}): #{e.message.lines.first&.strip}"
      ensure
        %w[SCREENSHOT_OUTPUT_DIR SCREENSHOT_APPEARANCE STORE_SCREENSHOT_VALUES].each { |key| ENV.delete("TEST_RUNNER_#{key}") }
      end
    end
  end
  sh("xcrun simctl ui '#{simulator[:udid]}' appearance light", log: false)
  release_simulator(simulator, options)
  FastlaneCore::UI.user_error!("Captures failed, nothing composed:\n#{failures.join("\n")}") unless failures.empty?
end

def png_info(file)
  output, status = Open3.capture2("sips", "-g", "pixelWidth", "-g", "pixelHeight", "-g", "hasAlpha", file)
  FastlaneCore::UI.user_error!("Can't read #{file}") unless status.success?
  {
    width: output[/pixelWidth: (\d+)/, 1].to_i,
    height: output[/pixelHeight: (\d+)/, 1].to_i,
    alpha: output[/hasAlpha: (\w+)/, 1] == "yes"
  }
end

def check_store_captures(locales, captures_dir)
  problems = locales.flat_map do |locale|
    files = Dir.glob(File.join(captures_dir, locale, "AppStore", "*.png"))
    next ["#{locale}: no captures (run without capture:false)"] if files.empty?

    files.filter_map do |file|
      info = png_info(file)
      next if [info[:width], info[:height]] == STORE_CAPTURE_SIZE

      "#{locale}/#{File.basename(file)}: #{info[:width]}×#{info[:height]}, expected #{STORE_CAPTURE_SIZE.join('×')} (iPhone 17)"
    end
  end
  FastlaneCore::UI.user_error!("Captures don't fit:\n#{problems.join("\n")}") unless problems.empty?
end

def check_store_screenshots(locales)
  problems = locales.flat_map do |locale|
    files = Dir.glob(File.join(STORE_SCREENSHOTS_OUTPUT_DIR, locale, "*.png"))
    expected = STORE_SCREENSHOT_BOARDS * STORE_SCREENSHOT_SIZES.count
    list = files.count == expected ? [] : ["#{locale}: #{files.count} files, expected #{expected}"]
    list + files.filter_map do |file|
      info = png_info(file)
      if info[:alpha]
        "#{locale}/#{File.basename(file)}: has an alpha channel"
      elsif !STORE_SCREENSHOT_SIZES.include?([info[:width], info[:height]])
        "#{locale}/#{File.basename(file)}: #{info[:width]}×#{info[:height]} is not a store size"
      end
    end
  end
  FastlaneCore::UI.user_error!("Screenshot check failed:\n#{problems.join("\n")}") unless problems.empty?
end
