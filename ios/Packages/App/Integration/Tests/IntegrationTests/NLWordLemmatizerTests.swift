import NaturalLanguage
import XCTest
@testable import Integration

final class NLWordLemmatizerTests: XCTestCase {
    func testLemmasGiveBaseFormsWhereTheLanguageHasThem() throws {
        try XCTSkipUnless(
            NLTagger.availableTagSchemes(for: .word, language: .english).contains(.lemma),
            "No English lemmas on this simulator"
        )

        let lemmas = NLWordLemmatizer().lemmas(in: "groceries and cars", languageCode: "en")

        XCTAssertEqual(lemmas["groceries"], "grocery")
        XCTAssertEqual(lemmas["cars"], "car")
    }

    func testLanguageWithoutLemmas_GivesNone() {
        XCTAssertEqual(NLWordLemmatizer().lemmas(in: "cars", languageCode: "zz"), [:])
    }
}
