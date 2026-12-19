import CoreUI
import XCTest

/// The Settings sheet.
final class SettingsScreenshotTests: BaseScreenshotTest {
    /// The top, with the header card (Penpot "Settings - Free", "Settings / Light|Dark").
    func test_default() {
        launch()
        openSettings()
        _ = waitFor(UITestIdentifiers.Settings.headerCard)
        capture("Default")
    }

    /// Scrolled to About: Support Keep and Rate app ("Settings / Light|Dark — Scrolled").
    func test_scrolled() {
        launch()
        openSettings()
        revealElement(UITestIdentifiers.Settings.eraseDataRow, in: UITestIdentifiers.Settings.list)
        capture("Scrolled")
    }

    /// Scrolled to About in a build with tips off (Release 1.0): Rate app alone in the card.
    func test_tipsOff() {
        launch(extraArguments: ["-dev.mock.donationOutcome", "off"])
        openSettings()
        revealElement(UITestIdentifiers.Settings.eraseDataRow, in: UITestIdentifiers.Settings.list)
        capture("Tips Off")
    }

    /// Manage with the Recurring row and its rule count.
    func test_manage() {
        launch(fixture: Constants.fixture)
        tapTab(UITestIdentifiers.TabBar.transactions)
        // The fixture's rules are stored before their drafts are generated.
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: Constants.draftAmount), timeout: 15)
        openSettings()
        revealElement(UITestIdentifiers.Settings.recurringRow, in: UITestIdentifiers.Settings.list)
        capture("Manage")
    }

    /// The First day of week row after Date format, and its picker (Penpot
    /// "Settings — First Day of Week" and "First Day of Week Picker").
    func test_firstDayOfWeek() {
        launch(fixture: "demo")
        openSettings()
        revealElement(UITestIdentifiers.Settings.firstWeekdayRow, in: UITestIdentifiers.Settings.list)
        capture("First Day of Week")
        tapElement(UITestIdentifiers.Settings.firstWeekdayRow)
        _ = waitFor(UITestIdentifiers.Settings.firstWeekdayOption(0))
        capture("First Day of Week Picker")
    }

    /// Settings › Appearance: the selected theme's checkmark in the accent color.
    func test_themePicker() {
        launch()
        openSettingsDestination(UITestIdentifiers.Settings.themeRow)
        assertNavigationBarTitle(Constants.themeTitle)
        capture("Theme Picker")
    }

    /// Settings › Language: names in primary text, native names in secondary text.
    func test_appLanguagePicker() {
        launch()
        openSettingsDestination(UITestIdentifiers.Settings.appLanguageRow)
        assertNavigationBarTitle(Constants.appLanguageTitle)
        capture("App Language Picker")
    }

    /// Settings › Recognition Language (VoiceInput's picker).
    func test_voiceLanguagePicker() {
        launch()
        openSettingsDestination(UITestIdentifiers.Settings.voiceLanguageRow)
        assertNavigationBarTitle(Constants.voiceLanguageTitle)
        capture("Voice Language Picker")
    }
}

// MARK: - Constants

private enum Constants {
    static let fixture = "recurring"
    /// The Phone plan rule's draft for today.
    static let draftAmount = "25"
    static let themeTitle = "Appearance"
    static let appLanguageTitle = "Language"
    static let voiceLanguageTitle = "Recognition Language"
}
