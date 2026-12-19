import Assets
import CoreDomain
import XCTest
@testable import Accounts

final class AccountsSummaryTests: XCTestCase {
    // MARK: - Grouping

    func testCategoryGroups_AreOrderedByKindAndSkipEmptyKinds() {
        let summary = makeSummary([
            account("Card", .creditCard, balance: -100),
            account("Wallet", .cash, balance: 50),
            account("Bank", .bankAccount, balance: 200),
            account("PayPal", .eWallet, balance: 10),
            account("Pension", .investment, balance: 300)
        ])

        XCTAssertEqual(summary.groups.map(\.title), [
            Strings.Accounts.groupCashAndBank,
            Strings.Accounts.groupSavingsAndInvestments,
            Strings.Accounts.groupCredit
        ])
        XCTAssertEqual(summary.groups[0].accounts.map(\.name), ["Wallet", "Bank", "PayPal"])
        XCTAssertEqual(summary.groups[1].accounts.map(\.name), ["Pension"])
        XCTAssertEqual(summary.groups[2].accounts.map(\.name), ["Card"])
    }

    func testTypeGroups_FollowPickerOrderAndSkipEmptyTypes() {
        let summary = makeSummary([
            account("Card", .creditCard, balance: -100),
            account("Wallet", .cash, balance: 50),
            account("PayPal", .eWallet, balance: 10),
            account("Pension", .investment, balance: 300)
        ], grouping: .type)

        XCTAssertEqual(summary.groups.map(\.title), [
            Strings.Accounts.accountTypeName(.cash),
            Strings.Accounts.accountTypeName(.eWallet),
            Strings.Accounts.accountTypeName(.creditCard),
            Strings.Accounts.accountTypeName(.investment)
        ])
        XCTAssertEqual(summary.groups[0].accounts.map(\.name), ["Wallet"])
        XCTAssertEqual(summary.groups[1].accounts.map(\.name), ["PayPal"])
        XCTAssertEqual(summary.groups[2].accounts.map(\.name), ["Card"])
        XCTAssertEqual(summary.groups[3].accounts.map(\.name), ["Pension"])
    }

    func testCurrencyGroups_AreAlphabeticalByCode() {
        let summary = makeSummary([
            account("Euro Cash", .cash, balance: 5, currency: "EUR"),
            account("Pounds", .bankAccount, balance: 80, currency: "GBP"),
            account("Dollars", .cash, balance: 50)
        ], grouping: .currency)

        // The header shows the raw code, matching the row subtitle.
        XCTAssertEqual(summary.groups.map(\.title), ["EUR", "GBP", "USD"])
        XCTAssertEqual(summary.groups[0].accounts.map(\.name), ["Euro Cash"])
        XCTAssertEqual(summary.groups[1].accounts.map(\.name), ["Pounds"])
        XCTAssertEqual(summary.groups[2].accounts.map(\.name), ["Dollars"])
    }

    // MARK: - Default account first

    func testCategoryGroups_ListTheDefaultAccountFirstInItsGroup() {
        let summary = makeSummary([
            account("Wallet", .cash, balance: 50),
            account("Card", .creditCard, balance: -100),
            account("Bank", .bankAccount, balance: 200),
            account("PayPal", .eWallet, balance: 10)
        ], defaultAccountId: "PayPal")

        XCTAssertEqual(summary.groups[0].accounts.map(\.name), ["PayPal", "Wallet", "Bank"])
        XCTAssertEqual(summary.groups[1].accounts.map(\.name), ["Card"])
        XCTAssertEqual(summary.groups[0].subtotal, 260)
    }

    func testTypeGroups_ListTheDefaultAccountFirstInItsGroup() {
        let summary = makeSummary([
            account("Wallet", .cash, balance: 50),
            account("Pocket", .cash, balance: 5),
            account("Jar", .cash, balance: 1),
            account("Card", .creditCard, balance: -100)
        ], grouping: .type, defaultAccountId: "Jar")

        XCTAssertEqual(summary.groups[0].accounts.map(\.name), ["Jar", "Wallet", "Pocket"])
        XCTAssertEqual(summary.groups[1].accounts.map(\.name), ["Card"])
    }

    func testCurrencyGroups_ListTheDefaultAccountFirstInItsGroup() {
        let summary = makeSummary([
            account("Euro Cash", .cash, balance: 5, currency: "EUR"),
            account("Dollars", .cash, balance: 50),
            account("Euro Bank", .bankAccount, balance: 80, currency: "EUR"),
            account("Euro Card", .creditCard, balance: -20, currency: "EUR")
        ], grouping: .currency, defaultAccountId: "Euro Bank")

        XCTAssertEqual(summary.groups[0].accounts.map(\.name), ["Euro Bank", "Euro Cash", "Euro Card"])
        XCTAssertEqual(summary.groups[1].accounts.map(\.name), ["Dollars"])
    }

    func testDefaultAccountAlreadyFirst_KeepsTheOrder() {
        let summary = makeSummary([
            account("Wallet", .cash, balance: 50),
            account("Bank", .bankAccount, balance: 200)
        ], defaultAccountId: "Wallet")

        XCTAssertEqual(summary.groups[0].accounts.map(\.name), ["Wallet", "Bank"])
    }

    func testNoOrUnknownDefaultAccount_KeepsStoreOrder() {
        let accounts = [
            account("Wallet", .cash, balance: 50),
            account("Bank", .bankAccount, balance: 200),
            account("PayPal", .eWallet, balance: 10)
        ]

        XCTAssertEqual(makeSummary(accounts).groups[0].accounts.map(\.name), ["Wallet", "Bank", "PayPal"])
        XCTAssertEqual(
            makeSummary(accounts, defaultAccountId: "deleted").groups[0].accounts.map(\.name),
            ["Wallet", "Bank", "PayPal"]
        )
    }

    func testCurrencyGroups_UnknownCodeGetsItsOwnSectionUnderTheRawCode() {
        let summary = makeSummary(
            [account("Old ledger", .cash, balance: 1, currency: "XYZ")],
            grouping: .currency
        )

        XCTAssertEqual(summary.groups.map(\.title), ["XYZ"])
        XCTAssertEqual(summary.groups[0].accounts.map(\.name), ["Old ledger"])
    }

    func testInitStoredValue_ReadsRawValuesAndFallsBackToCategory() {
        XCTAssertEqual(AccountsGrouping(storedValue: "category"), .category)
        XCTAssertEqual(AccountsGrouping(storedValue: "type"), .type)
        XCTAssertEqual(AccountsGrouping(storedValue: "currency"), .currency)
        // Never set, or written by a newer app.
        XCTAssertEqual(AccountsGrouping(storedValue: nil), .category)
        XCTAssertEqual(AccountsGrouping(storedValue: "purpose"), .category)
    }

    func testGroupKind_MapsEveryAccountType() {
        XCTAssertEqual(AccountGroupKind(.cash), .cashAndBank)
        XCTAssertEqual(AccountGroupKind(.bankAccount), .cashAndBank)
        XCTAssertEqual(AccountGroupKind(.eWallet), .cashAndBank)
        XCTAssertEqual(AccountGroupKind(.savings), .savingsAndInvestments)
        XCTAssertEqual(AccountGroupKind(.investment), .savingsAndInvestments)
        XCTAssertEqual(AccountGroupKind(.creditCard), .credit)
        XCTAssertEqual(AccountGroupKind(.loan), .credit)
        XCTAssertEqual(AccountGroupKind(.other), .other)
    }

    func testGroupTypes_CoverEveryTypeOnceInPickerOrder() {
        let listed = AccountGroupKind.allCases.flatMap(\.types)

        XCTAssertEqual(Set(listed), Set(AccountType.allCases))
        XCTAssertEqual(listed.count, AccountType.allCases.count)
        XCTAssertEqual(AccountGroupKind.cashAndBank.types, [.cash, .bankAccount, .eWallet])
        XCTAssertEqual(AccountGroupKind.savingsAndInvestments.types, [.savings, .investment])
        XCTAssertEqual(AccountGroupKind.credit.types, [.creditCard, .loan])
        XCTAssertEqual(AccountGroupKind.other.types, [.other])
    }

    // MARK: - Totals

    func testTotals_MatchAccountBalances() {
        let summary = makeSummary([
            account("Checking", .bankAccount, balance: 3240.50),
            account("Savings", .bankAccount, balance: 12000),
            account("Cash", .cash, balance: 350),
            account("Card", .creditCard, balance: -450.20)
        ])

        XCTAssertEqual(summary.groups[0].subtotal, Decimal(string: "15590.5"))
        XCTAssertEqual(summary.groups[1].subtotal, Decimal(string: "-450.2"))
        XCTAssertEqual(summary.assets, Decimal(string: "15590.5"))
        XCTAssertEqual(summary.liabilities, Decimal(string: "-450.2"))
        XCTAssertEqual(summary.netWorth, Decimal(string: "15140.3"))
    }

    func testGroupSubtotals_ConvertToTheSummaryCurrencyForEachGrouping() {
        // A EUR rate of 0.5 (units per 1 USD) doubles EUR into USD; GBP has no rate, so its
        // subtotal converts 1:1.
        let accounts = [
            account("Euro Cash", .cash, balance: 4, currency: "EUR"),
            account("Euro Bank", .bankAccount, balance: 6, currency: "EUR"),
            account("Pounds", .bankAccount, balance: 80, currency: "GBP")
        ]
        let rates = ["USD": 1, "EUR": 0.5] as [String: Double]

        let byCurrency = AccountsSummary(accounts: accounts, grouping: .currency, currencyCode: "USD", ratesByCode: rates)
        XCTAssertEqual(byCurrency.groups.map(\.title), ["EUR", "GBP"])
        XCTAssertEqual(byCurrency.groups[0].subtotal, 20, "EUR accounts should sum converted: (4 + 6) ÷ 0.5")
        XCTAssertEqual(byCurrency.groups[1].subtotal, 80, "A missing rate converts 1:1")

        // The same accounts split by kind, with both EUR accounts in Cash & Bank.
        let byCategory = AccountsSummary(accounts: accounts, grouping: .category, currencyCode: "USD", ratesByCode: rates)
        XCTAssertEqual(byCategory.groups.map(\.title), [Strings.Accounts.groupCashAndBank])
        XCTAssertEqual(byCategory.groups[0].subtotal, 100, "(4 + 6) ÷ 0.5 + 80")
    }

    func testAssetsAndLiabilities_FollowTheBalanceSignNotTheType() {
        let summary = makeSummary([
            account("Overpaid card", .creditCard, balance: 20),
            account("Overdraft", .bankAccount, balance: -30)
        ])

        XCTAssertEqual(summary.assets, 20)
        XCTAssertEqual(summary.liabilities, -30)
        XCTAssertEqual(summary.netWorth, -10)
    }

    func testNetWorth_SkipsAccountsExcludedFromTotal_ButSubtotalsKeepThem() {
        let summary = makeSummary([
            account("Bank", .bankAccount, balance: 100),
            account("Hidden", .bankAccount, balance: 40, isIncludedInTotal: false)
        ])

        XCTAssertEqual(summary.netWorth, 100)
        XCTAssertEqual(summary.groups[0].subtotal, 140)
    }

    func testEmptyAccounts_GivesZeroTotalsAndNoGroups() {
        let summary = makeSummary([])

        XCTAssertTrue(summary.groups.isEmpty)
        XCTAssertEqual(summary.netWorth, 0)
    }

    // MARK: - Currency conversion

    func testTotals_ConvertToTheSummaryCurrency() {
        // Rates are units per 1 USD.
        let summary = AccountsSummary(
            accounts: [
                account("USD", .bankAccount, balance: 100),
                account("EUR", .bankAccount, balance: 50, currency: "EUR")
            ],
            currencyCode: "USD",
            ratesByCode: ["USD": 1, "EUR": 0.5]
        )

        XCTAssertEqual(summary.currencyCode, "USD")
        XCTAssertEqual(summary.groups[0].subtotal, 200)
        XCTAssertEqual(summary.netWorth, 200)
    }

    func testMissingRate_ConvertsOneToOne() {
        let summary = AccountsSummary(
            accounts: [account("GBP", .cash, balance: 10, currency: "GBP")],
            currencyCode: "USD",
            ratesByCode: ["USD": 1]
        )

        XCTAssertEqual(summary.netWorth, 10)
    }

    func testTotals_ConvertBetweenCurrenciesWithNonUnitRates() {
        // Rates are units per 1 USD; the summary is in EUR, so both rates take part.
        let summary = AccountsSummary(
            accounts: [
                account("Pounds", .bankAccount, balance: 80, currency: "GBP"),
                account("Dollars", .cash, balance: 100)
            ],
            currencyCode: "EUR",
            ratesByCode: ["USD": 1, "EUR": 0.92, "GBP": 0.8]
        )

        XCTAssertEqual(summary.groups[0].subtotal, Decimal(string: "184"))
        XCTAssertEqual(summary.netWorth, Decimal(string: "184"))
    }

    func testMissingTargetRate_ConvertsOneToOne() {
        let summary = AccountsSummary(
            accounts: [account("Dollars", .cash, balance: 10)],
            currencyCode: "EUR",
            ratesByCode: ["USD": 1]
        )

        XCTAssertEqual(summary.netWorth, 10)
    }

    func testNonPositiveRate_ConvertsOneToOne() {
        let summary = AccountsSummary(
            accounts: [account("Euros", .cash, balance: 10, currency: "EUR")],
            currencyCode: "USD",
            ratesByCode: ["USD": 1, "EUR": 0]
        )

        XCTAssertEqual(summary.netWorth, 10)
    }
}

// MARK: - Private Methods

private extension AccountsSummaryTests {
    func makeSummary(
        _ accounts: [Account],
        grouping: AccountsGrouping = .category,
        defaultAccountId: String? = nil
    ) -> AccountsSummary {
        AccountsSummary(
            accounts: accounts,
            grouping: grouping,
            defaultAccountId: defaultAccountId,
            currencyCode: "USD",
            ratesByCode: [:]
        )
    }

    func account(
        _ name: String,
        _ type: AccountType,
        balance: Decimal,
        currency: String = "USD",
        isIncludedInTotal: Bool = true
    ) -> Account {
        Account(
            id: name,
            name: name,
            type: type,
            currencyCode: currency,
            initialBalance: Amount(balance),
            isIncludedInTotal: isIncludedInTotal
        )
    }
}
