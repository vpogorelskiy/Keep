import CoreUI
import XCTest

/// Base for screen screenshot suites (`<Screen>ScreenshotTests`), run by
/// `bundle exec fastlane screen_screenshots screen:<Screen>`.
///
/// One test method = one state. A test launches the app (optionally with a data fixture), brings
/// the screen into the state with the `BaseUITest` helpers, then calls `capture(_:)`:
///
///     final class AccountsScreenshotTests: BaseScreenshotTest {
///         func test_populated() {
///             launch(fixture: "demo")
///             openAccounts()
///             _ = waitFor(UITestIdentifiers.Accounts.row(name: "Everyday Card"))
///             capture("Populated")
///         }
///     }
///
/// Files: `<output>/<Screen>/<State> — <Light|Dark>.png`, matching the Penpot board names
/// `Screen / Mode — State`.
class BaseScreenshotTest: BaseUITest {
    /// Folder and file-name prefix. Defaults to the class name without `ScreenshotTests`.
    var screenName: String {
        let typeName = String(describing: type(of: self))
        return typeName.hasSuffix(Constants.classSuffix)
            ? String(typeName.dropLast(Constants.classSuffix.count))
            : typeName
    }

    override func setUpWithError() throws {
        // Don't launch here: each test picks its fixture and launch arguments in `launch(...)`.
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        configureAppLog()
    }

    /// Launches the app on a clean store, loading `fixture` (`Resources/Fixtures/<name>.fixture.json`
    /// in Integration) once the store is ready.
    func launch(fixture: String? = nil, extraArguments: [String] = []) {
        var arguments = baseLaunchArguments
        if let fixture {
            arguments += [AppLaunchArguments.uiFixture, fixture]
        }
        app.launchArguments = arguments + extraArguments
        app.launch()
    }

    /// `launch(fixture:extraArguments:)` in another language and region (`"(ru)"`, `"ru_RU"`): the base
    /// arguments pin English, so their language and region are replaced.
    func launch(
        fixture: String? = nil,
        languages: String,
        locale: String,
        extraArguments: [String] = []
    ) {
        var arguments = baseLaunchArguments
        for key in [Constants.languagesKey, Constants.localeKey] {
            if let index = arguments.firstIndex(of: key) {
                arguments.removeSubrange(index...index + 1)
            }
        }
        arguments += [Constants.languagesKey, languages, Constants.localeKey, locale]
        if let fixture {
            arguments += [AppLaunchArguments.uiFixture, fixture]
        }
        app.launchArguments = arguments + extraArguments
        app.launch()
    }

    /// Takes a screenshot of the current screen. The lane runs every suite once per appearance,
    /// so each call yields `<State> — Light.png` in one run and `<State> — Dark.png` in the other.
    func capture(_ state: String, file: StaticString = #filePath, line: UInt = #line) {
        // Let the last navigation settle (animations are off in UI-testing launches).
        RunLoop.current.run(until: Date().addingTimeInterval(Constants.settleDelay))

        let name = "\(state) — \(ScreenshotEnvironment.appearanceTitle)"
        let screenshot = XCUIScreen.main.screenshot()

        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(screenName) — \(name)"
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let directory = ScreenshotEnvironment.outputDirectory?.appendingPathComponent(screenName, isDirectory: true) else {
            return
        }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try screenshot.pngRepresentation.write(to: directory.appendingPathComponent("\(name).png"))
        } catch {
            XCTFail("Couldn't write screenshot '\(name)': \(error)", file: file, line: line)
        }
    }

    private enum Constants {
        static let classSuffix = "ScreenshotTests"
        static let settleDelay: TimeInterval = 0.5
        static let languagesKey = "-AppleLanguages"
        static let localeKey = "-AppleLocale"
    }
}
