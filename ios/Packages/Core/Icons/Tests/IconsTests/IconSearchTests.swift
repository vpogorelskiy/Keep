import Foundation
import NaturalLanguage
import XCTest
@testable import Icons

final class IconSearchTests: XCTestCase {
    // MARK: - Text

    func testNormalizationLowercasesAndStripsDiacritics() {
        XCTAssertEqual(IconText.normalized("Café Müll"), "cafe mull")
        XCTAssertEqual(IconText.words("Salary / wages, 2nd"), ["salary", "wages", "2nd"])
    }

    func testOneEditDistance() {
        XCTAssertTrue(IconText.isWithinOneEdit("groceries", "grocries"))
        XCTAssertTrue(IconText.isWithinOneEdit("coffee", "cofefe"))
        XCTAssertTrue(IconText.isWithinOneEdit("taxi", "taxis"))
        XCTAssertTrue(IconText.isWithinOneEdit("petrol", "petrel"))
        XCTAssertFalse(IconText.isWithinOneEdit("coffee", "toffees"))
        XCTAssertFalse(IconText.isWithinOneEdit("car", "card2"))
    }

    func testLemmasGiveBaseFormsWhereTheLanguageHasThem() throws {
        try XCTSkipUnless(
            NLTagger.availableTagSchemes(for: .word, language: .english).contains(.lemma),
            "No English lemmas on this simulator"
        )

        let lemmas = IconText.lemmas(in: "groceries and cars", language: Constants.english)

        XCTAssertEqual(lemmas["groceries"], "grocery")
        XCTAssertEqual(lemmas["cars"], Constants.car)
        XCTAssertNil(lemmas["and"], "a word that is its own base form isn't listed")
    }

    func testLemmasAreEmptyForALanguageWithoutThem() {
        XCTAssertEqual(IconText.lemmas(in: "cars", language: Constants.languageWithoutLemmas), [:])
    }

    // MARK: - Ranking

    func testCarRanksCarsBeforeCardsAndCarrots() throws {
        let results = Self.search.results(for: Constants.car, language: Constants.english)

        XCTAssertEqual(results.first, Constants.car)
        let lastCar = try XCTUnwrap(Constants.carFamily.compactMap(results.firstIndex).max())
        for other in Constants.notCars {
            let index = try XCTUnwrap(results.firstIndex(of: other), other)
            XCTAssertGreaterThan(index, lastCar, other)
        }
    }

    func testBlankQueryHasNoResults() {
        XCTAssertEqual(Self.search.results(for: "  ", language: Constants.english), [])
    }

    func testEveryWordMustMatch() {
        let results = Self.search.results(for: Constants.publicTransport, language: Constants.english)

        XCTAssertEqual(results.first, Constants.publicTransportation)
        XCTAssertFalse(results.contains(Constants.car))
    }

    func testDiacriticsAreIgnored() {
        XCTAssertEqual(Self.search.results(for: "Müll", language: Constants.german).first, Constants.trashCan)
        XCTAssertEqual(Self.search.results(for: "mull", language: Constants.german).first, Constants.trashCan)
    }

    func testOneTypoStillFindsLongWords() {
        XCTAssertTrue(Self.search.results(for: "grocries", language: Constants.english).contains(Constants.salad))
        XCTAssertFalse(Self.search.results(for: "cer", language: Constants.english).contains(Constants.car))
    }

    func testAppLanguageMatchesComeBeforeEnglish() throws {
        let german = Self.search.results(for: Constants.germanCar, language: Constants.german)
        XCTAssertEqual(german.first, Constants.car)

        // "groceries" isn't German: only the English fallback finds it.
        let englishFallback = Self.search.results(for: Constants.groceries, language: Constants.german)
        XCTAssertTrue(englishFallback.contains(Constants.salad))

        let russian = Self.search.results(for: Constants.russianCar, language: Constants.russian)
        XCTAssertTrue(russian.prefix(Constants.topResults).contains(Constants.car))
    }

    func testRegionalLanguageUsesItsOwnWords() {
        let british = Self.search.results(for: Constants.petrol, language: Constants.britishEnglish)

        XCTAssertEqual(british.first, Constants.gasStation)
    }

    /// Every golden query's expected icons are found, ahead of its excluded ones.
    func testGoldenQueries() throws {
        let goldenURL = Self.fixturesURL.appendingPathComponent(Constants.goldenFile)
        // Xcode Cloud runs tests on a machine without the source checkout (ADR 0054); locally the file is
        // there, and ci_post_clone.sh checks the golden queries' words with validate_icon_metadata.py.
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: goldenURL.path),
            "\(Constants.goldenFile) isn't on this machine (no source checkout)"
        )
        let data = try Data(contentsOf: goldenURL)
        let golden = try JSONDecoder().decode([String: [GoldenQuery]].self, from: data)
        XCTAssertFalse(golden.isEmpty)

        for (language, queries) in golden {
            for query in queries {
                let results = Self.search.results(for: query.query, language: language)
                let label = "\(language): \(query.query)"
                let expectedIndexes = query.expect.map { results.firstIndex(of: $0) }
                XCTAssertFalse(expectedIndexes.contains(nil), "\(label): expected \(query.expect), got \(results.prefix(10))")
                let lastExpected = expectedIndexes.compactMap { $0 }.max() ?? 0
                for excluded in query.exclude ?? [] {
                    if let index = results.firstIndex(of: excluded) {
                        XCTAssertGreaterThan(index, lastExpected, "\(label): \(excluded)")
                    }
                }
            }
        }
    }

    // MARK: - Private Variables

    private struct GoldenQuery: Decodable {
        let query: String
        let expect: [String]
        let exclude: [String]?
    }

    private static let search = IconSearch(catalog: IconsTestSupport.catalog)
    private static let fixturesURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent(Constants.fixturesFolder)

    // MARK: - Constants

    private enum Constants {
        static let english = "en"
        static let britishEnglish = "en-GB"
        static let german = "de"
        static let russian = "ru"
        static let languageWithoutLemmas = "zz"
        static let car = "car"
        static let germanCar = "Auto"
        static let russianCar = "машина"
        static let carFamily = ["car", "car-rental", "car-service", "car-wash", "carpool"]
        static let notCars = ["carrot", "debit-card", "bank-cards", "card-payment"]
        static let publicTransport = "public transport"
        static let publicTransportation = "public-transportation"
        static let trashCan = "trash-can"
        static let salad = "salad"
        static let groceries = "groceries"
        static let petrol = "petrol"
        static let gasStation = "gas-station"
        static let topResults = 3
        static let fixturesFolder = "Fixtures"
        static let goldenFile = "IconGoldenQueries.json"
    }
}
