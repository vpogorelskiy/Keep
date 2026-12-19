@testable import CoreDomain
import XCTest

/// The test vectors of `docs/contracts/sync-document.md` → Merchant categories, literally: Android
/// must produce the same ids. Lidl, Pet Zone Sm and Mp459 Mm Sremska Mitrovic are merchants Wallet sent on a
/// device; the Pet Zone Sm vector adds spaces to show the trimming.
final class MerchantKeyTests: XCTestCase {
    func testContractVectors() {
        for vector in Constants.vectors {
            XCTAssertEqual(MerchantKey.normalized(vector.merchant), vector.normalized, "\(vector.merchant.debugDescription)")
            XCTAssertEqual(MerchantKey.id(for: vector.merchant), vector.id, "\(vector.merchant.debugDescription)")
        }
    }

    func testDecomposedAndPrecomposedSpelling_HaveTheSameId() {
        XCTAssertEqual(MerchantKey.id(for: "Cafe\u{301}\tBar\n"), MerchantKey.id(for: "Caf\u{E9} Bar"))
    }

    func testCaseAndSpacing_DontChangeTheId() {
        XCTAssertEqual(MerchantKey.id(for: "LIDL"), MerchantKey.id(for: " lidl "))
    }

    func testEmptyOrWhitespaceOnlyMerchant_HasNoId() {
        XCTAssertNil(MerchantKey.normalized(""))
        XCTAssertNil(MerchantKey.id(for: " \t\n\u{A0}"))
    }

    func testMapping_FromMerchant_UsesTheKeyAndKeepsTheSpellingAsSent() throws {
        let mapping = try XCTUnwrap(MerchantCategory(merchant: "  Pet  Zone Sm ", categoryId: "pets"))

        XCTAssertEqual(mapping.id, "d1c29599bf4024610ca7bef4d5fc6d6f489c690e2942db994105ec989bd4ad55")
        XCTAssertEqual(mapping.merchant, "  Pet  Zone Sm ")
        XCTAssertNil(MerchantCategory(merchant: "  ", categoryId: "pets"))
    }

    // MARK: - Constants

    private enum Constants {
        struct Vector {
            let merchant: String
            let normalized: String
            let id: String
        }

        static let vectors = [
            Vector(
                merchant: "Lidl",
                normalized: "lidl",
                id: "712739d2658cd5ca8abba130cb35e9015aa0df2fbc0013a931aa854589146aee"
            ),
            Vector(
                merchant: "  Pet  Zone Sm ",
                normalized: "pet zone sm",
                id: "d1c29599bf4024610ca7bef4d5fc6d6f489c690e2942db994105ec989bd4ad55"
            ),
            Vector(
                merchant: "Mp459 Mm Sremska Mitrovic",
                normalized: "mp459 mm sremska mitrovic",
                id: "b8ff9c562b2b95c4eeeae55f08362fe95fdb33747ef96cc36cf60f02b9544fc3"
            ),
            Vector(
                merchant: "Cafe\u{301}\tBar\n",
                normalized: "caf\u{E9} bar",
                id: "77c27f218ef2e6654d9bff5b9464a291f8acf8b288423ec55755d5d740df190b"
            ),
            Vector(
                merchant: "МАКСИ\u{A0}Нови Сад",
                normalized: "макси нови сад",
                id: "296765f7eaba69f12b0aa9cf8c932418f4e635a8d42723e9d772f7c9e288f4df"
            ),
            Vector(
                merchant: "İSTANBUL ΟΔΟΣ",
                normalized: "i\u{307}stanbul οδος",
                id: "c291de8bd6f0cc8a649e9f6442dfd91de197c6db14b733cb5ec535091e0b1a70"
            )
        ]
    }
}
