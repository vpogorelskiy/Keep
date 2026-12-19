import Assets
import XCTest
@testable import Accounts

final class AccountRowSubtitleTests: XCTestCase {
    func testRowSubtitle_IsTypeAndCurrencyOnly() {
        // The default account is marked by a star after its name, never in the subtitle.
        XCTAssertEqual(Strings.Accounts.rowSubtitle(typeName: "Cash", currencyCode: "USD"), "Cash · USD")
    }
}
