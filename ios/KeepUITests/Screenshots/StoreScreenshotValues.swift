import Foundation

/// What `AppStoreScreenshotTests` types and looks for in one store language. `fastlane store_screenshots`
/// writes a `values.json` per language (`scripts/store_screenshots/make_fixtures.py`) and passes its path as
/// `TEST_RUNNER_STORE_SCREENSHOT_VALUES`; without it the tests use English and the bundled fixtures.
struct StoreScreenshotValues: Decodable, Equatable {
    // MARK: - Public Variables

    /// `-AppleLanguages` value, e.g. `de`.
    let appLanguage: String
    /// `-AppleLocale` value, e.g. `de_DE`.
    let appleLocale: String
    /// Bundled fixture name or absolute `.fixture.json` path.
    let fixture: String
    /// The same with Apple Pay drafts.
    let draftsFixture: String
    let amount: String
    /// Groceries, in the run's language.
    let category: String
    let note: String
    /// "Morning coffee", one of today's rows: the list has loaded.
    let firstRowAmount: String
    /// Yesterday's "Supermarket", listed only once a longer period is shown.
    let earlierRowAmount: String
    let transcript: String
    let receiptTotal: String
    let groceriesPart: String
    let pharmacyPart: String
    let pharmacy: String
    let clothing: String
    /// The first Apple Pay draft.
    let draftAmount: String

    /// From `STORE_SCREENSHOT_VALUES`, or English. A file that can't be read stops the run: capturing
    /// English screens into another language's folder would go unnoticed.
    static var current: StoreScreenshotValues {
        guard let path = ProcessInfo.processInfo.environment[Constants.environmentKey], !path.isEmpty else {
            return english
        }
        do {
            return try JSONDecoder().decode(StoreScreenshotValues.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        } catch {
            fatalError("Can't read the store screenshot values at \(path): \(error)")
        }
    }

    // MARK: - Constants

    private static let english = StoreScreenshotValues(
        appLanguage: "en",
        appleLocale: "en_US",
        fixture: "appstore",
        draftsFixture: "appstore-drafts",
        amount: "42.80",
        category: "Groceries",
        note: "Weekend groceries",
        firstRowAmount: "4.8",
        earlierRowAmount: "86.45",
        transcript: "Coffee and a croissant, eight fifty, cash",
        receiptTotal: "120",
        groceriesPart: "62.40",
        pharmacyPart: "18",
        pharmacy: "Pharmacy & medicine",
        clothing: "Clothing & shoes",
        draftAmount: "23.4"
    )

    private enum Constants {
        static let environmentKey = "STORE_SCREENSHOT_VALUES"
    }
}
