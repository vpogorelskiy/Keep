import CoreDomain
import XCTest

final class TagNameTests: XCTestCase {
    // MARK: - Single name

    func test_normalized_trimsWhitespaceAndNewlines() {
        XCTAssertEqual(TagName.normalized("  trip\n\t"), "trip")
    }

    func test_normalized_lowercases() {
        XCTAssertEqual(TagName.normalized("Coffee"), "coffee")
        XCTAssertEqual(TagName.normalized("ÄPFEL"), "äpfel")
    }

    func test_normalized_lowercasesWithTheRootLocale() {
        // Turkish rules would give "istanbul" (and a dotless "ı" for "I"); the root locale keeps the
        // dot as a combining mark, as Kotlin's `lowercase(Locale.ROOT)` does.
        XCTAssertEqual(
            TagName.normalized("İSTANBUL").map { Array($0.unicodeScalars) },
            Array("i\u{307}stanbul".unicodeScalars)
        )
    }

    func test_normalized_usesTheGreekFinalSigma() {
        XCTAssertEqual(
            TagName.normalized("ΟΔΟΣ ΣΑΣ").map { Array($0.unicodeScalars) },
            Array("οδος σας".unicodeScalars)
        )
    }

    func test_normalized_composesToNFC() {
        let decomposed = "Cafe\u{301}"
        let composed = "caf\u{E9}"

        // String == compares canonically, so check the stored scalars too.
        XCTAssertEqual(TagName.normalized(decomposed), composed)
        XCTAssertEqual(TagName.normalized(decomposed).map { Array($0.unicodeScalars) }, Array(composed.unicodeScalars))
    }

    func test_normalized_keepsInnerSpaces() {
        XCTAssertEqual(TagName.normalized(" Road  Trip "), "road  trip")
    }

    func test_normalized_isNilWhenNothingIsLeft() {
        XCTAssertNil(TagName.normalized(""))
        XCTAssertNil(TagName.normalized(" \n "))
    }

    // MARK: - Lists

    func test_normalizedList_dropsEmptyNamesAndDuplicatesKeepingFirstPosition() {
        XCTAssertEqual(
            TagName.normalized(["Trip", " ", "food", "TRIP ", "kids", "Food"]),
            ["trip", "food", "kids"]
        )
    }

    func test_normalizedList_ofEmptyListIsEmpty() {
        XCTAssertEqual(TagName.normalized([String]()), [])
    }
}
