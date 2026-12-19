import Assets
import WalletPaymentsApi
import XCTest
@testable import WalletPayments

final class WalletPaymentNotificationContentTests: XCTestCase {
    func testCompleteDraft_listsAmountMerchantCategoryAndAccount() {
        let content = WalletPaymentNotificationContent(notice: notice(category: "Groceries"))

        XCTAssertEqual(content.title, Strings.WalletPayments.notificationTitle)
        XCTAssertEqual(content.body, "RSD 580.00 · Lidl · Groceries · Dinar card")
    }

    func testMissingPartsAreLeftOut() {
        let content = WalletPaymentNotificationContent(notice: notice(amount: nil, merchant: ""))

        XCTAssertEqual(content.body, "Dinar card\n\(Strings.WalletPayments.notificationAmountUnreadable)")
    }

    func testEveryProblemGetsItsLineInAFixedOrder() {
        let content = WalletPaymentNotificationContent(
            notice: notice(amount: nil, account: nil, issues: [.noRate, .noAccount, .amountUnreadable])
        )

        XCTAssertEqual(content.body, [
            "Lidl",
            Strings.WalletPayments.notificationAmountUnreadable,
            Strings.WalletPayments.notificationNoAccount,
            Strings.WalletPayments.notificationNoRate
        ].joined(separator: "\n"))
    }
}

// MARK: - Private Methods

private extension WalletPaymentNotificationContentTests {
    func notice(
        amount: String? = "RSD 580.00",
        merchant: String? = "Lidl",
        category: String? = nil,
        account: String? = "Dinar card",
        issues: Set<WalletPaymentIssue>? = nil
    ) -> WalletPaymentNotice {
        WalletPaymentNotice(
            draftId: "d1",
            amount: amount,
            merchant: merchant,
            category: category,
            account: account,
            issues: issues ?? (amount == nil ? [.amountUnreadable] : [])
        )
    }
}
