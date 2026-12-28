@testable import CoreUtilities
import TestSupport
import XCTest

@MainActor
final class AppDateFormatterTests: XCTestCase {
    // `Foundation.`: a skipstone module has a `UserDefaults` of its own on Android, which needs the JVM.
    private var defaults: Foundation.UserDefaults!
    private var suiteName: String!
    private var storage: UserDefaultsStorage!

    // `async`, so that they run on the main actor on Android too.
    override func setUp() async throws {
        try await super.setUp()
        suiteName = "AppDateFormatterTests.\(UUID().uuidString)"
        defaults = Foundation.UserDefaults(suiteName: suiteName)
        storage = UserDefaultsStorage(defaults: defaults)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        try await super.tearDown()
    }

    // MARK: - Day

    func testDayFormatsInUSLocale() {
        let sut = makeSUT(locale: "en_US")
        let expected: [AppDateFormat: String] = [
            .systemFull: "October 30, 2026",
            .systemShort: "Oct 30, 2026",
            .monthDayText: "Oct 30, 2026",
            .dayMonthNumeric: "30.10.2026",
            .monthDayNumeric: "10/30/2026",
            .iso: "2026-10-30",
        ]
        for format in AppDateFormat.allCases {
            XCTAssertEqual(sut.string(fromDay: Self.date, format: format), expected[format], "\(format)")
        }
    }

    func testSystemFormatsFollowLocale() {
        let german = makeSUT(locale: "de_DE")
        XCTAssertEqual(german.string(fromDay: Self.date, format: .systemFull), "30. Oktober 2026")
        XCTAssertEqual(german.string(fromDay: Self.date, format: .systemShort), "30.10.2026")

        let russian = makeSUT(locale: "ru_RU")
        XCTAssertTrue(russian.string(fromDay: Self.date, format: .systemFull).hasPrefix("30 октября 2026"))
        XCTAssertTrue(russian.string(fromDay: Self.date, format: .systemShort).hasPrefix("30 окт. 2026"))
    }

    func testDayUsesSelectedFormat() {
        let sut = makeSUT(locale: "en_US")
        sut.setFormat(.iso)
        XCTAssertEqual(sut.string(fromDay: Self.date), "2026-10-30")
    }

    // MARK: - Month & Year

    func testMonthIsTextualForTextualFormats() {
        let sut = makeSUT(locale: "en_US")
        for format in [AppDateFormat.systemFull, .systemShort, .monthDayText] {
            sut.setFormat(format)
            XCTAssertEqual(sut.string(fromMonth: 10, year: 2026), "October 2026", "\(format)")
        }
    }

    func testSystemMonthIsNumericWhenLocaleDateStyleIsNumeric() {
        let sut = makeSUT(locale: "de_DE")
        XCTAssertEqual(sut.string(fromDay: Self.date, format: .systemShort), "30.10.2026")
        XCTAssertEqual(sut.string(fromMonth: 10, year: 2026), "10.2026")
    }

    func testTextualFormatKeepsMonthNameWhenLocaleDateStyleIsNumeric() {
        let sut = makeSUT(locale: "de_DE")
        for format in [AppDateFormat.systemFull, .monthDayText] {
            sut.setFormat(format)
            XCTAssertEqual(sut.string(fromMonth: 10, year: 2026), "Oktober 2026", "\(format)")
        }
    }

    func testMonthFollowsNumericFormats() {
        let sut = makeSUT(locale: "en_US")
        let expected: [AppDateFormat: String] = [
            .dayMonthNumeric: "10.2026",
            .monthDayNumeric: "10/2026",
            .iso: "2026-10",
        ]
        for (format, string) in expected {
            sut.setFormat(format)
            XCTAssertEqual(sut.string(fromMonth: 10, year: 2026), string, "\(format)")
        }
    }

    func testSystemMonthDropsTrailingDay() {
        // ko_KR medium date: "2026. 10. 30."
        let sut = makeSUT(locale: "ko_KR")
        XCTAssertEqual(sut.string(fromMonth: 10, year: 2026), "2026. 10.")
    }

    func testSystemMonthDropsLeadingDay() {
        // cs_CZ medium date: "30. 10. 2026"; the space kind varies by OS version, so ignore it.
        let sut = makeSUT(locale: "cs_CZ")
        let month = sut.string(fromMonth: 10, year: 2026)
        XCTAssertEqual(month.unicodeScalars.filter { !CharacterSet.whitespaces.contains($0) }.map(String.init).joined(), "10.2026")
    }

    // MARK: - Calendar & Digits

    func testFixedFormatsUseGregorianCalendar() {
        let sut = makeSUT(locale: "th_TH")
        XCTAssertEqual(sut.string(fromDay: Self.date, format: .iso), "2026-10-30")
        XCTAssertTrue(sut.string(fromDay: Self.date, format: .monthDayText).hasSuffix("2026"))
    }

    func testNumericFormatsUseWesternDigits() {
        let sut = makeSUT(locale: "ar_EG")
        XCTAssertEqual(sut.string(fromDay: Self.date, format: .dayMonthNumeric), "30.10.2026")
        sut.setFormat(.iso)
        XCTAssertEqual(sut.string(fromMonth: 10, year: 2026), "2026-10")
    }

    // MARK: - Persistence & Notifications

    func testDefaultsToSystemShort() {
        XCTAssertEqual(makeSUT(locale: "en_US").format, .systemShort)
    }

    func testStoredSystemValueMapsToSystemShort() {
        defaults.set("system", forKey: UserDefaultsKey.appDateFormat.rawValue)
        XCTAssertEqual(makeSUT(locale: "en_US").format, .systemShort)
    }

    func testUnknownStoredValueFallsBackToSystemShort() {
        defaults.set("bogus", forKey: UserDefaultsKey.appDateFormat.rawValue)
        XCTAssertEqual(makeSUT(locale: "en_US").format, .systemShort)
    }

    func testSetFormatPersists() {
        makeSUT(locale: "en_US").setFormat(.monthDayNumeric)

        XCTAssertEqual(storage.appDateFormat, .monthDayNumeric)
        XCTAssertEqual(makeSUT(locale: "en_US").format, .monthDayNumeric)
    }

    func testFormatUpdatesSendTheNewFormatAfterItIsApplied() async {
        let sut = makeSUT(locale: "en_US")
        let formats = StreamRecorder(sut.formatUpdates())
        await waitUntil { formats.values == [.systemShort] }

        sut.setFormat(.iso)
        sut.setFormat(.iso)

        await waitUntil { formats.values == [.systemShort, .iso] }
        formats.stop()
    }

    func testFormatUpdatesResendTheCurrentFormatOnSystemLocaleAndTimeZoneChange() async {
        let sut = makeSUT(locale: "en_US")
        let formats = StreamRecorder(sut.formatUpdates())
        await waitUntil { formats.values.count == 1 }

        NotificationCenter.default.post(name: NSLocale.currentLocaleDidChangeNotification, object: nil)
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)

        // Each notification re-sends the current format: the formatter cache is rebuilt, so readers
        // re-format even though the value is the same.
        await waitUntil { formats.values.count == 3 }
        formats.stop()
        XCTAssertEqual(formats.values, [.systemShort, .systemShort, .systemShort])
        XCTAssertEqual(sut.string(fromDay: Self.date), "Oct 30, 2026")
    }

    /// The format keeps its value, so only the formatter's own revision redraws the views that show dates.
    func testSystemLocaleChange_InvalidatesWhatFormattedADate() async {
        let sut = makeSUT(locale: "en_US")
        let invalidated = invalidation(of: "a formatted day") { _ = sut.string(fromDay: Self.date) }

        NotificationCenter.default.post(name: NSLocale.currentLocaleDidChangeNotification, object: nil)

        await fulfillment(of: [invalidated], timeout: 2)
    }

    /// Views fill the formatter cache while they draw: observing it would redraw the others each time.
    func testFormattingWithAnotherFormat_DoesNotInvalidateWhatFormattedADate() async {
        let sut = makeSUT(locale: "en_US")
        let invalidated = invalidation(of: "a formatted day") { _ = sut.string(fromDay: Self.date) }
        invalidated.isInverted = true

        _ = sut.string(fromDay: Self.date, format: .iso)

        // Observation reports a change synchronously, so there is nothing to wait for.
        await fulfillment(of: [invalidated], timeout: 0)
    }

    // MARK: - Helpers

    private static let date: Date = {
        Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 30, hour: 12))!
    }()

    private func makeSUT(locale identifier: String) -> AppDateFormatter {
        AppDateFormatter(storage: storage, locale: Locale(identifier: identifier))
    }
}
