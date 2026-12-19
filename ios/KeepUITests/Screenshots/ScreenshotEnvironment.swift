import Foundation

/// Settings the `screen_screenshots` Fastlane lane passes to the test runner. `xcodebuild` forwards
/// `TEST_RUNNER_<NAME>` environment variables to the runner as `<NAME>`.
///
/// The lane sets the simulator's appearance itself (`simctl ui … appearance`) and runs the suites
/// once per appearance; switching it from inside a test (`XCUIDevice.appearance`) doesn't reliably
/// reach the app.
enum ScreenshotEnvironment {
    /// Host folder the PNGs are written to (the simulator runner shares the Mac's file system).
    /// `nil` when the tests run outside the lane, e.g. from Xcode: screenshots are then only
    /// attached to the test result.
    static var outputDirectory: URL? {
        guard let path = environment[Constants.outputDirectoryKey], !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    /// Mode part of the file name for this run: "Light" or "Dark", from `SCREENSHOT_APPEARANCE`.
    /// "Light" when unset.
    static var appearanceTitle: String {
        let value = (environment[Constants.appearanceKey] ?? "").trimmingCharacters(in: .whitespaces)
        return value.isEmpty ? Constants.defaultAppearance : value.capitalized
    }

    private static var environment: [String: String] { ProcessInfo.processInfo.environment }

    private enum Constants {
        static let outputDirectoryKey = "SCREENSHOT_OUTPUT_DIR"
        static let appearanceKey = "SCREENSHOT_APPEARANCE"
        static let defaultAppearance = "Light"
    }
}
