@testable import CoreUtilities
import TestSupport
import XCTest

@MainActor
final class AppLocaleTests: XCTestCase {
    // MARK: - Constructors

    // `async`, so that they run on the main actor on Android too.
    override func setUp() async throws {
        try await super.setUp()
        suiteName = "AppLocaleTests.\(UUID().uuidString)"
        defaults = Foundation.UserDefaults(suiteName: suiteName)
    }

    override func tearDown() async throws {
        AppLocale.use(nil)
        defaults.removePersistentDomain(forName: suiteName)
        try await super.tearDown()
    }

    // MARK: - Public Methods

    func testSettings_AppLanguageWithoutRegion_TakesTheDeviceRegion() {
        let settings = AppLocale.Settings(appLanguageTag: "de", deviceLanguageTag: "en-US")

        XCTAssertEqual(settings.locale.language.languageCode?.identifier, "de")
        XCTAssertEqual(settings.locale.region?.identifier, "US")
    }

    func testSettings_AppLanguageWithRegion_KeepsIt() {
        let settings = AppLocale.Settings(appLanguageTag: "de-AT", deviceLanguageTag: "en-US")

        XCTAssertEqual(settings.locale.identifier, "de_AT")
        XCTAssertEqual(settings.locale.region?.identifier, "AT")
    }

    func testSettings_AnotherDeviceRegion_DoesNotChangeTheAppRegionsFormats() {
        let settings = AppLocale.Settings(appLanguageTag: "en-US", deviceLanguageTag: "de-DE")

        XCTAssertEqual(1234.5.formatted(.number.locale(settings.locale)), "1,234.5")
    }

    func testSettings_AnUntranslatedLanguage_FormatsInEnglishWithItsRegion() {
        let settings = AppLocale.Settings(appLanguageTag: "ja-JP", deviceLanguageTag: "ja-JP")

        XCTAssertEqual(settings.locale.identifier, "en_JP")
    }

    func testSettings_Serbian_FormatsInLatinScript() {
        let settings = AppLocale.Settings(appLanguageTag: "sr-RS", deviceLanguageTag: "sr-RS")

        XCTAssertEqual(settings.locale.language.script?.identifier, "Latn")
    }

    func testSettings_FirstWeekday_FollowsTheDeviceRegion() {
        XCTAssertEqual(AppLocale.Settings(appLanguageTag: "de-DE", deviceLanguageTag: "en-US").firstWeekday, 1)
        XCTAssertEqual(AppLocale.Settings(appLanguageTag: "en-US", deviceLanguageTag: "de-DE").firstWeekday, 2)
    }

    func testSettings_FirstWeekday_FollowsTheRegionalPreference() {
        let settings = AppLocale.Settings(appLanguageTag: "en-US", deviceLanguageTag: "en-US-u-fw-mon")

        XCTAssertEqual(settings.firstWeekday, 2)
    }

    func testTranslation_NamesTheCatalogsLanguage() {
        let expected = [
            "de-AT": "de", "en-US": "en", "en-GB": "en-GB", "pt-PT": "pt", "pt-BR": "pt-BR", "nb-NO": "nb",
            "sr-Latn-RS": "sr-Latn", "ja-JP": "en"
        ]
        for (tag, translation) in expected {
            XCTAssertEqual(AppLanguage.translation(for: Locale(identifier: tag)), translation, tag)
        }
    }

    /// The tags of Android's `locales_config.xml`.
    func testCuratedId_OfEveryTagAndroidOffers_IsThePickersId() {
        let tags = [
            "cs", "da", "de", "en", "en-GB", "es", "fi", "fr", "hu", "it", "nb", "nl", "pl", "pt", "pt-BR", "ro", "ru", "sk",
            "sr-Latn", "sv", "uk"
        ]

        XCTAssertEqual(Set(tags.map(AppLanguage.curatedId)), Set(AppLanguage.curated.map(\.id)))
        XCTAssertEqual(AppLanguage.curatedId(for: "de"), "de-DE")
        XCTAssertEqual(AppLanguage.curatedId(for: "en"), "en-US")
        XCTAssertEqual(AppLanguage.curatedId(for: "pt"), "pt-PT")
        XCTAssertEqual(AppLanguage.curatedId(for: "de-AT"), "de-DE")
        XCTAssertEqual(AppLanguage.curatedId(for: "sr-Latn-RS"), "sr-Latn")
    }

    func testCuratedId_OfAnotherLanguage_IsTheTagItself() {
        XCTAssertEqual(AppLanguage.curatedId(for: "ja"), "ja")
    }

    func testApp_WithoutSettings_IsFoundationsCurrent() {
        AppLocale.use(nil)

        XCTAssertEqual(Locale.app, Locale.current)
        XCTAssertEqual(Calendar.app, Calendar.current)
    }

    func testApp_WithSettings_UsesTheirLocaleAndFirstWeekday() {
        AppLocale.use(AppLocale.Settings(appLanguageTag: "de-DE", deviceLanguageTag: "en-US"))

        XCTAssertEqual(Locale.app.identifier, "de_DE")
        XCTAssertEqual(Calendar.app.locale?.identifier, "de_DE")
        XCTAssertEqual(Calendar.app.firstWeekday, 1)
        XCTAssertEqual(Calendar.app.monthSymbols[2], "März")
    }

    func testApp_WithGermanSettings_FormatsAmountsInGerman() {
        AppLocale.use(AppLocale.Settings(appLanguageTag: "de-DE", deviceLanguageTag: "de-DE"))

        XCTAssertEqual(CurrencyFormatter.format(amount: 1234.5, currencyCode: "EUR"), "1.234,50\u{a0}€")
    }

    func testUse_AChange_PostsTheLocaleNotificationOnce() {
        let settings = AppLocale.Settings(appLanguageTag: "de-DE", deviceLanguageTag: "de-DE")
        let posted = expectation(forNotification: NSLocale.currentLocaleDidChangeNotification, object: nil)
        posted.assertForOverFulfill = true

        AppLocale.use(settings)
        AppLocale.use(settings)

        wait(for: [posted], timeout: 1)
    }

    func testAppDateFormatter_WithoutAFixedLocale_FollowsTheSettingsSetLater() async {
        let storage = UserDefaultsStorage(defaults: defaults)
        let sut = AppDateFormatter(storage: storage)
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 30)) ?? Date()
        AppLocale.use(AppLocale.Settings(appLanguageTag: "en-US", deviceLanguageTag: "en-US"))
        XCTAssertEqual(sut.string(fromDay: date, format: .systemFull), "October 30, 2026")

        AppLocale.use(AppLocale.Settings(appLanguageTag: "de-DE", deviceLanguageTag: "de-DE"))

        // The cached formatter goes when the notification reaches the main queue.
        await waitUntil { sut.string(fromDay: date, format: .systemFull) == "30. Oktober 2026" }
        sut.setFormat(.systemShort)
        XCTAssertEqual(sut.string(fromMonth: 10, year: 2026), "10.2026")
    }

    func testAppCalendar_SystemFirstWeekday_IsTheDeviceRegions() {
        AppLocale.use(AppLocale.Settings(appLanguageTag: "de-DE", deviceLanguageTag: "en-US"))
        let sut = AppCalendar(storage: UserDefaultsStorage(defaults: defaults))

        XCTAssertEqual(sut.calendar.firstWeekday, 1)
        XCTAssertEqual(sut.calendar.locale?.identifier, "de_DE")
        sut.setFirstWeekday(.saturday)
        XCTAssertEqual(sut.calendar.firstWeekday, 7)
    }

    func testAppCalendar_SettingsChange_SendsTheNewCalendar() async {
        let sut = AppCalendar(storage: UserDefaultsStorage(defaults: defaults))
        let calendars = StreamRecorder(sut.calendarUpdates())
        await waitUntil { calendars.values.count == 1 }

        AppLocale.use(AppLocale.Settings(appLanguageTag: "de-DE", deviceLanguageTag: "en-US"))

        await waitUntil { calendars.values.last?.locale?.identifier == "de_DE" }
        calendars.stop()
        XCTAssertEqual(calendars.values.last?.firstWeekday, 1)
    }

    // MARK: - Private Variables

    // `Foundation.`: a skipstone module has a `UserDefaults` of its own on Android, which needs the JVM.
    private var defaults: Foundation.UserDefaults!
    private var suiteName: String!
}
