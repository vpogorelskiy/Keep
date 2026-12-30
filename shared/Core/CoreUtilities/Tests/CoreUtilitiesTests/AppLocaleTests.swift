import XCTest
@testable import CoreUtilities

final class AppLocaleTests: XCTestCase {
    // MARK: - Constructors

    override func tearDown() {
        AppLocale.use(nil)
        super.tearDown()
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

    func testSettings_FirstWeekday_FollowsTheDeviceRegion() {
        XCTAssertEqual(AppLocale.Settings(appLanguageTag: "de-DE", deviceLanguageTag: "en-US").firstWeekday, 1)
        XCTAssertEqual(AppLocale.Settings(appLanguageTag: "en-US", deviceLanguageTag: "de-DE").firstWeekday, 2)
    }

    func testSettings_FirstWeekday_FollowsTheRegionalPreference() {
        let settings = AppLocale.Settings(appLanguageTag: "en-US", deviceLanguageTag: "en-US-u-fw-mon")

        XCTAssertEqual(settings.firstWeekday, 2)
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
}
