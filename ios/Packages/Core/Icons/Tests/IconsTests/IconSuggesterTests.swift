import Foundation
import XCTest
@testable import Icons

final class IconSuggesterTests: XCTestCase {
    // MARK: - Names

    func testTypicalNamesGetARelevantFirstSuggestion() {
        XCTAssertEqual(suggestions("Food").first, "cutlery")
        XCTAssertEqual(suggestions("Fuel").first, "gas-station")
        XCTAssertEqual(suggestions("Rent").first, "rent")
        XCTAssertEqual(suggestions("Petrol", language: Constants.britishEnglish).first, "gas-station")
        XCTAssertEqual(suggestions("Tankstelle", language: Constants.german).first, "gas-station")
    }

    func testBaseFormsFromTheLemmatizer_MatchWhatTheTypedFormDoesNot() {
        let lemmatizer = FakeLemmatizer(lemmas: ["Qwerty": "fuel"])
        let withLemmas = IconSuggester(search: Self.search, lemmatizer: lemmatizer)

        XCTAssertTrue(Self.suggester.suggestions(for: "Qwerty", language: Constants.english).isEmpty)
        XCTAssertTrue(withLemmas.suggestions(for: "Qwerty", language: Constants.english).contains("gas-station"))
        XCTAssertEqual(lemmatizer.requests, [FakeLemmatizer.Request(text: "Qwerty", languageCode: "en")])
    }

    func testLemmatizerIsAskedForTheLanguageWithoutItsRegion() {
        let lemmatizer = FakeLemmatizer(lemmas: [:])
        let suggester = IconSuggester(search: Self.search, lemmatizer: lemmatizer)

        _ = suggester.suggestions(for: "Petrol", language: Constants.britishEnglish)

        XCTAssertEqual(lemmatizer.requests.map(\.languageCode), ["en"])
    }

    func testLemmasAreNormalizedLikeWords() {
        let lemmatizer = FakeLemmatizer(lemmas: ["QWERTY": "FUEL"])
        let suggester = IconSuggester(search: Self.search, lemmatizer: lemmatizer)

        XCTAssertTrue(suggester.suggestions(for: "qwerty", language: Constants.english).contains("gas-station"))
    }

    func testUse_ReplacesTheLemmatizerForLaterSuggestions() {
        let suggester = IconSuggester(search: Self.search)
        let lemmatizer = FakeLemmatizer(lemmas: [:])

        suggester.use(lemmatizer)
        _ = suggester.suggestions(for: "Fuel", language: Constants.english)

        XCTAssertEqual(lemmatizer.requests.count, 1)
    }

    func testFillerWordsAreDropped() {
        XCTAssertEqual(suggestions("Fuel and other"), suggestions("Fuel"))
    }

    func testBrandsMatchOnlyByTheirOwnName() {
        XCTAssertEqual(suggestions("Netflix").first, "netflix")
        let debitCard = suggestions("Debit card")
        XCTAssertEqual(debitCard.first, "debit-card")
        XCTAssertFalse(debitCard.contains { IconsTestSupport.catalog.isBrand($0) }, "\(debitCard)")
    }

    func testSuggestionsAreCapped() {
        XCTAssertEqual(suggestions("Food").count, IconSuggester.defaultLimit)
        XCTAssertEqual(Self.suggester.suggestions(for: "Food", language: Constants.english, limit: 3).count, 3)
    }

    /// The icon of every default category and account (DefaultCategories.json, DefaultAccounts.json) is
    /// among the first three suggestions for its own name in nearly every language.
    func testDefaultNamesSuggestTheirDefaultIcon() throws {
        // Xcode Cloud runs tests on a machine without the source checkout (ADR 0054); locally the files are there.
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: Self.seedResourcesURL.path),
            "SQLiteStore's seed files aren't on this machine (no source checkout)"
        )
        let defaults = try Self.defaultItems()
        let iconByCategoryId = Dictionary(defaults.map { ($0.id, $0.icon) }) { first, _ in first }
        var total = 0
        var misses: [String] = []

        for item in defaults {
            let context = IconSuggestionContext(
                parentIconId: item.parentCategoryId.flatMap { iconByCategoryId[$0] },
                isIncome: item.type == Constants.income
            )
            for (language, name) in item.name {
                let suggested = Self.suggester.suggestions(for: name, context: context, language: language)
                guard !suggested.isEmpty else { continue }
                total += 1
                if !suggested.prefix(Constants.topSuggestions).contains(item.icon) {
                    misses.append("\(language) \"\(name)\": \(item.icon) not in \(suggested.prefix(Constants.topSuggestions))")
                }
            }
        }

        XCTAssertGreaterThan(total, Constants.minimumDefaultNames)
        let hitRate = Double(total - misses.count) / Double(total)
        XCTAssertGreaterThanOrEqual(hitRate, Constants.minimumHitRate, misses.joined(separator: "\n"))
    }

    // MARK: - Context

    func testParentSectionIsBoosted() {
        let withoutParent = suggestions("Repairs")
        let withParent = suggestions("Repairs", context: IconSuggestionContext(parentIconId: "car"))

        XCTAssertNotEqual(section(of: withoutParent.first), .transportation)
        XCTAssertEqual(section(of: withParent.first), .transportation)
    }

    func testIncomeBoostsFinance() {
        let expense = suggestions("Payment")
        let income = suggestions("Payment", context: IconSuggestionContext(isIncome: true))

        XCTAssertNotEqual(section(of: expense.first), .finance)
        XCTAssertEqual(section(of: income.first), .finance)
    }

    func testSiblingIconsAreBoosted() throws {
        let plain = suggestions("Bonus")
        let second = try XCTUnwrap(plain.dropFirst().first)

        let boosted = suggestions("Bonus", context: IconSuggestionContext(siblingIconIds: [second]))

        XCTAssertEqual(boosted.first, second)
    }

    func testNoMatchHasNoSuggestions() {
        let context = IconSuggestionContext(parentIconId: "car", siblingIconIds: ["salad"])

        XCTAssertEqual(suggestions("Other", context: context), [])
        XCTAssertEqual(suggestions("Qwxzv", context: context), [])
        XCTAssertEqual(suggestions("", context: context), [])
    }

    // MARK: - Private Variables

    struct DefaultItem: Decodable {
        let id: String
        let name: [String: String]
        let icon: String
        let type: String?
        let parentCategoryId: String?
    }

    private static let search = IconSearch(catalog: IconsTestSupport.catalog)
    private static let suggester = IconSuggester(search: search)

    /// `Packages/Services/SQLiteStore/Sources/SQLiteStore/Resources`, read from the source tree.
    private static let seedResourcesURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent(Constants.seedResourcesPath)
        .standardizedFileURL

    // MARK: - Constants

    private enum Constants {
        static let english = "en"
        static let britishEnglish = "en-GB"
        static let german = "de"
        static let income = "income"
        static let topSuggestions = 3
        static let minimumHitRate = 0.93
        static let minimumDefaultNames = 1000
        static let seedResourcesPath = "../../../../Services/SQLiteStore/Sources/SQLiteStore/Resources"
        static let seedFiles = ["DefaultCategories.json", "DefaultAccounts.json"]
    }
}

// MARK: - Private Methods

private extension IconSuggesterTests {
    static func defaultItems() throws -> [DefaultItem] {
        try Constants.seedFiles.flatMap { file in
            let data = try Data(contentsOf: seedResourcesURL.appendingPathComponent(file))
            return try JSONDecoder().decode([DefaultItem].self, from: data)
        }
    }

    func suggestions(
        _ name: String,
        context: IconSuggestionContext = IconSuggestionContext(),
        language: String = Constants.english
    ) -> [String] {
        Self.suggester.suggestions(for: name, context: context, language: language)
    }

    func section(of iconId: String?) -> IconSection? {
        IconsTestSupport.catalog.sections.first { $0.iconIds.contains(iconId ?? "") }?.section
    }
}

private final class FakeLemmatizer: WordLemmatizing, @unchecked Sendable {
    struct Request: Equatable {
        let text: String
        let languageCode: String
    }

    init(lemmas: [String: String]) {
        self.lemmas = lemmas
    }

    var requests: [Request] {
        lock.lock()
        defer { lock.unlock() }
        return recorded
    }

    func lemmas(
        in text: String,
        languageCode: String
    ) -> [String: String] {
        lock.lock()
        defer { lock.unlock() }
        recorded.append(Request(text: text, languageCode: languageCode))
        return lemmas
    }

    private let lemmas: [String: String]
    private let lock = NSLock()
    private var recorded: [Request] = []
}
