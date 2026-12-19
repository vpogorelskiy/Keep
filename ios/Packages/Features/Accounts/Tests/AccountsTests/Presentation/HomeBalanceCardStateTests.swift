import CoreDomain
import CoreUI
import XCTest
@testable import Accounts

/// Home's Balance card text: literal amounts, signs and the spoken label.
final class HomeBalanceCardStateTests: XCTestCase {
    func testShowsNetWorthAssetsAndLiabilitiesWithoutSigns() {
        let state = makeState([
            Account(id: "bank", name: "Bank", type: .bankAccount, currencyCode: "USD", initialBalance: 1000),
            Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD", initialBalance: -250)
        ])
        XCTAssertEqual(state.netWorth, "$750.00")
        XCTAssertEqual(state.netWorthKind, .balance(isNegative: false))
        XCTAssertEqual(state.assets, "$1,000.00")
        XCTAssertEqual(state.liabilities, "$250.00", "the sign comes from the kind, not the text")
        XCTAssertEqual(state.liabilitiesKind, .balance(isNegative: true))
        XCTAssertEqual(state.accessibilityLabel, "Net worth $750.00, Assets $1,000.00, Liabilities −$250.00")
    }

    func testNegativeNetWorthUsesTheNegativeKind() {
        let state = makeState([Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD", initialBalance: -200)])
        XCTAssertEqual(state.netWorth, "$200.00")
        XCTAssertEqual(state.netWorthKind, .balance(isNegative: true))
        XCTAssertEqual(state.assets, "$0.00")
        XCTAssertEqual(state.accessibilityLabel, "Net worth −$200.00, Assets $0.00, Liabilities −$200.00")
    }

    func testOtherCurrenciesAreConvertedWithTheRates() {
        let state = makeState(
            [Account(id: "eur", name: "Euro", type: .bankAccount, currencyCode: "EUR", initialBalance: 50)],
            rates: ["USD": 1, "EUR": 0.5]
        )
        XCTAssertEqual(state.netWorth, "$100.00")
    }

    func testExcludedAccountsDontCount() {
        let state = makeState([
            Account(id: "bank", name: "Bank", type: .bankAccount, currencyCode: "USD", initialBalance: 1000),
            Account(id: "loan", name: "Loan", type: .loan, currencyCode: "USD", initialBalance: -400, isIncludedInTotal: false)
        ])
        XCTAssertEqual(state.netWorth, "$1,000.00")
        XCTAssertEqual(state.liabilities, "$0.00")
    }

    func testNoAccountsShowZero() {
        let state = makeState([])
        XCTAssertEqual(state.netWorth, "$0.00")
        XCTAssertEqual(state.netWorthKind, .balance(isNegative: false))
    }
}

// MARK: - Private Methods

private extension HomeBalanceCardStateTests {
    func makeState(
        _ accounts: [Account],
        rates: [String: Double] = [:]
    ) -> HomeBalanceCardState {
        HomeBalanceCardState(
            summary: AccountsSummary(accounts: accounts, currencyCode: "USD", ratesByCode: rates),
            locale: Locale(identifier: "en_US")
        )
    }
}
