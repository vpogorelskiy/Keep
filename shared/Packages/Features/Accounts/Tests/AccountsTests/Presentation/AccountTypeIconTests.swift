import AccountsApi
import CoreDomain
import Icons
import XCTest
@testable import Accounts

final class AccountTypeIconTests: XCTestCase {
    func testEveryTypeIcon_IsInTheCatalogue() {
        for type in AccountType.allCases {
            XCTAssertTrue(IconCatalog.shared.contains(type.iconId), "\(type): \(type.iconId)")
        }
    }

    func testTypeIcons_AreDistinct() {
        let icons = AccountType.allCases.map(\.iconId)

        XCTAssertEqual(Set(icons).count, icons.count)
    }
}
