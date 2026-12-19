import CoreUI
import XCTest
@testable import Transactions

final class AmountInputBufferTests: XCTestCase {
    func testDigits_AppendAtEnd() {
        XCTAssertEqual(apply([.digit(1), .digit(2)]), "12")
    }

    func testLeadingZeros_AreDropped() {
        XCTAssertEqual(apply([.digit(0), .digit(0), .digit(7)]), "7")
    }

    func testSeparator_OnEmpty_StartsWithZero() {
        XCTAssertEqual(apply([.decimalSeparator, .digit(5)]), "0.5")
    }

    func testSeparator_OnlyOnce() {
        XCTAssertEqual(apply([.digit(1), .decimalSeparator, .digit(2), .decimalSeparator, .digit(3)]), "1.23")
    }

    func testZerosAfterSeparator_AreKept() {
        XCTAssertEqual(apply([.digit(1), .decimalSeparator, .digit(0), .digit(0)]), "1.00")
    }

    func testDelete_RemovesLastCharacter() {
        XCTAssertEqual(apply([.digit(1), .decimalSeparator, .delete]), "1")
    }

    func testDelete_OnEmpty_StaysEmpty() {
        XCTAssertEqual(apply([.delete]), "")
    }
}

// MARK: - Private Methods

private extension AmountInputBufferTests {
    func apply(_ keys: [KeypadKey], to input: String = "") -> String {
        keys.reduce(input) { AmountInputBuffer.applying($1, to: $0) }
    }
}
