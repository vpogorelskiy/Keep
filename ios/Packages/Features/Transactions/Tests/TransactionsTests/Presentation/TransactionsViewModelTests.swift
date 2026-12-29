import Analytics
import Assets
import TestSupport
import XCTest
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import Observation
@testable import Transactions

@MainActor
final class TransactionsViewModelTests: XCTestCase {
    var sut: TransactionsViewModel!
    /// The screen's `.task`: the first load, then the changes.
    var activation: Task<Void, Never>?
    var deps: StubTransactionsViewModelDeps!

    var mockGetTransactions: MockGetTransactionsUseCase { deps.getTransactions }
    var mockGetSummary: MockGetTransactionSummaryUseCase { deps.summary }
    var mockDeleteTransaction: MockDeleteTransactionUseCase { deps.deleteTransaction }
    var mockGetAccounts: MockGetAccountsUseCase { deps.accounts }
    var mockGetCategories: MockGetCategoriesUseCase { deps.categories }
    var mockGetCurrencies: MockGetCurrenciesUseCase { deps.currencies }
    var mockDrafts: MockDraftStore { deps.drafts }
    var mockGetDateBounds: MockGetTransactionDateBoundsUseCase { deps.dateBounds }
    var appCalendar: AppCalendar { deps.appCalendar }
    var appDateFormatter: AppDateFormatter { deps.appDateFormatter }

    override func setUp() async throws {
        deps = StubTransactionsViewModelDeps()
        mockGetCurrencies.currencies = [
            Currency(id: "USD", name: "US Dollar", symbol: "$", country: "USA", exchangeRate: 1.0),
            Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 1.1),  // 1 USD = 1.1 EUR
            Currency(id: "RUB", name: "Russian Ruble", symbol: "₽", country: "Russia", exchangeRate: 90.0)  // 1 USD = 90 RUB
        ]
    }

    override func tearDown() async throws {
        activation?.cancel()
        activation = nil
        sut = nil
        deps = nil
    }

    // MARK: - Initial State Tests

    func testInitialState() async {
        // Given
        createSUT()

        // Wait for initialization
        try? await Task.sleep(nanoseconds: 100_000_000)

        // Then
        XCTAssertEqual(sut.transactions, [])
        XCTAssertFalse(sut.isLoading)
    }

    // MARK: - Net Amount Tests (No Account Selected)

    func testNetAmount_NoAccountSelected_ExpenseIsNegative() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 50.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: Date())
        ]
        createSUT(selectedAccountId: nil)
        await waitUntil { self.sut.netAmount == -50.0 }

        // Then
        XCTAssertEqual(sut.netAmount, -50.0, "Expense should be negative")
    }

    func testNetAmount_NoAccountSelected_IncomeIsPositive() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .income, fromAmount: 0, toAmount: 1000.0, fromAccountId: "", toAccountId: "account-1", date: Date())
        ]
        createSUT(selectedAccountId: nil)
        await waitUntil { self.sut.netAmount == 1000.0 }

        // Then
        XCTAssertEqual(sut.netAmount, 1000.0, "Income should be positive")
    }

    func testNetAmount_NoAccountSelected_TransfersAreExcluded() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "account-2", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "icon", color: "#00FF00")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 50.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: Date()),
            Transaction(id: "2", type: .income, fromAmount: 0, toAmount: 100.0, fromAccountId: "", toAccountId: "account-1", date: Date()),
            Transaction(id: "3", type: .transfer, fromAmount: 200.0, toAmount: 200.0, fromAccountId: "account-1", toAccountId: "account-2", date: Date())
        ]
        createSUT(selectedAccountId: nil)
        await waitUntil { self.sut.netAmount == 50.0 }

        // Then
        XCTAssertEqual(sut.netAmount, 50.0, "Transfer should be excluded from net amount: -50 + 100 + 0 = 50")
    }

    func testNetAmount_NoAccountSelected_MixedTransactions() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 25.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: Date()),
            Transaction(id: "2", type: .expense, fromAmount: 75.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: Date()),
            Transaction(id: "3", type: .income, fromAmount: 0, toAmount: 200.0, fromAccountId: "", toAccountId: "account-1", date: Date()),
            Transaction(id: "4", type: .income, fromAmount: 0, toAmount: 50.0, fromAccountId: "", toAccountId: "account-1", date: Date())
        ]
        createSUT(selectedAccountId: nil)
        await waitUntil { self.sut.netAmount == 150.0 }

        // Then
        XCTAssertEqual(sut.netAmount, 150.0, "Net: -25 - 75 + 200 + 50 = 150")
    }

    // MARK: - Net Amount Tests (Account Selected - Transfers as Expenses)

    func testNetAmount_AccountSelected_TransferFromAccountIsExpense() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "account-2", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "icon", color: "#00FF00")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .transfer, fromAmount: 100.0, toAmount: 100.0, fromAccountId: "account-1", toAccountId: "account-2", date: Date())
        ]
        createSUT(selectedAccountId: "account-1")
        await waitUntil { self.sut.netAmount == -100.0 }

        // Then
        XCTAssertEqual(sut.netAmount, -100.0, "Transfer FROM selected account should be negative (expense)")
    }

    // MARK: - Net Amount Tests (Account Selected - Transfers as Income)

    func testNetAmount_AccountSelected_TransferToAccountIsIncome() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "account-2", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "icon", color: "#00FF00")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .transfer, fromAmount: 100.0, toAmount: 100.0, fromAccountId: "account-1", toAccountId: "account-2", date: Date())
        ]
        createSUT(selectedAccountId: "account-2")
        await waitUntil { self.sut.netAmount == 100.0 }

        // Then
        XCTAssertEqual(sut.netAmount, 100.0, "Transfer TO selected account should be positive (income)")
    }

    func testNetAmount_AccountSelected_MixedWithTransfers() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "account-2", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "icon", color: "#00FF00")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 50.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: Date()),
            Transaction(id: "2", type: .income, fromAmount: 0, toAmount: 200.0, fromAccountId: "", toAccountId: "account-1", date: Date()),
            Transaction(id: "3", type: .transfer, fromAmount: 100.0, toAmount: 100.0, fromAccountId: "account-1", toAccountId: "account-2", date: Date())
        ]
        createSUT(selectedAccountId: "account-1")
        await waitUntil { self.sut.netAmount == 50.0 }

        // Then
        XCTAssertEqual(sut.netAmount, 50.0, "Net for account-1: -50 + 200 - 100 = 50")
    }

    // MARK: - Multi-Currency Tests

    func testNetAmount_MultiCurrency_ConvertsToDefaultCurrency() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "usd-account", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "eur-account", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "icon", color: "#00FF00")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 100.0, toAmount: 0, fromAccountId: "usd-account", toAccountId: "", date: Date()),  // -100 USD
            Transaction(id: "2", type: .expense, fromAmount: 110.0, toAmount: 0, fromAccountId: "eur-account", toAccountId: "", date: Date())   // -110 EUR = -100 USD (rate 1.1)
        ]
        createSUT(selectedAccountId: nil)
        await waitUntil { self.sut.netAmount == -200.0 }

        // Then
        XCTAssertEqual(sut.netAmount, -200.0, "Should convert EUR to USD: -100 + (-110/1.1) = -200")
    }

    func testNetAmount_MultiCurrency_WithIncome() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "usd-account", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "rub-account", name: "RUB Account", type: .cash, currencyCode: "RUB", icon: "icon", color: "#0000FF")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .income, fromAmount: 0, toAmount: 1000.0, fromAccountId: "", toAccountId: "usd-account", date: Date()),     // 1000 USD
            Transaction(id: "2", type: .income, fromAmount: 0, toAmount: 9000.0, fromAccountId: "", toAccountId: "rub-account", date: Date())      // 9000 RUB = 100 USD (rate 90)
        ]
        createSUT(selectedAccountId: nil)
        await waitUntil { self.sut.netAmount == 1100.0 }

        // Then
        XCTAssertEqual(sut.netAmount, 1100.0, "Should convert RUB to USD: 1000 + (9000/90) = 1100")
    }

    func testNetAmount_MultiCurrency_SumsBeforeRounding() async {
        // Given: each 1 PLN converts to 0.33333… USD; rounding each one first would total 0.9999.
        mockGetCurrencies.currencies.append(
            Currency(id: "PLN", name: "Zloty", symbol: "zł", country: "Poland", exchangeRate: 3.0)
        )
        mockGetAccounts.accounts = [
            Account(id: "pln-account", name: "PLN Account", type: .cash, currencyCode: "PLN", icon: "icon", color: "#0000FF")
        ]
        mockGetTransactions.transactionsToReturn = (1...3).map { index in
            Transaction(id: "\(index)", type: .income, fromAmount: 0, toAmount: 1, fromAccountId: "", toAccountId: "pln-account", date: Date())
        }
        createSUT(selectedAccountId: nil)
        await waitUntil { self.sut.netAmount == 1 }

        // Then
        XCTAssertEqual(sut.netAmount, 1)
    }

    func testNetAmount_MultiCurrency_AccountSelected_TransfersDifferentCurrencies() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "usd-account", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "eur-account", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "icon", color: "#00FF00")
        ]
        mockGetTransactions.transactionsToReturn = [
            // Transfer 100 USD to EUR account (receives 85 EUR)
            Transaction(id: "1", type: .transfer, fromAmount: 100.0, toAmount: 85.0, fromAccountId: "usd-account", toAccountId: "eur-account", date: Date())
        ]
        createSUT(selectedAccountId: "usd-account")
        await waitUntil { self.sut.netAmount == -100.0 }

        // Then
        XCTAssertEqual(sut.netAmount, -100.0, "Transfer FROM usd-account should be -100 USD")
    }

    // MARK: - Section Tests

    func testSections_GroupsByDate() async {
        // Given: the 15th and 14th of this month, so both days are in the selected month (on the 1st,
        // "yesterday" belonged to the previous month and was filtered out)
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month], from: Date())
        components.day = 15
        components.hour = 12
        let today = calendar.date(from: components)!
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let initialPeriod = SelectedPeriod.month(components.month!, year: components.year!)

        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetCategories.categories = []
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 50.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today),
            Transaction(id: "2", type: .expense, fromAmount: 30.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today),
            Transaction(id: "3", type: .income, fromAmount: 0, toAmount: 100.0, fromAccountId: "", toAccountId: "account-1", date: yesterday)
        ]
        createSUT(selectedAccountId: nil, initialSelectedPeriod: initialPeriod)
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then
        let sections = sut.sections
        XCTAssertEqual(sections.count, 2, "Should have 2 sections (today and yesterday)")
    }

    func testSections_CalculatesTotalsCorrectly_NoAccountSelected() async {
        // Given
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "account-2", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "icon", color: "#00FF00")
        ]
        mockGetCategories.categories = []
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 50.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today),
            Transaction(id: "2", type: .income, fromAmount: 0, toAmount: 100.0, fromAccountId: "", toAccountId: "account-1", date: today),
            Transaction(id: "3", type: .transfer, fromAmount: 200.0, toAmount: 200.0, fromAccountId: "account-1", toAccountId: "account-2", date: today)
        ]
        createSUT(selectedAccountId: nil)
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then
        let sections = sut.sections
        XCTAssertEqual(sections.count, 1)
        XCTAssertEqual(sections.first?.dayTotal, 50.0, "Section total should exclude transfers: -50 + 100 + 0 = 50")
    }

    func testSections_CalculatesTotalsCorrectly_AccountSelected() async {
        // Given
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "account-2", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "icon", color: "#00FF00")
        ]
        mockGetCategories.categories = []
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 50.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today),
            Transaction(id: "2", type: .income, fromAmount: 0, toAmount: 100.0, fromAccountId: "", toAccountId: "account-1", date: today),
            Transaction(id: "3", type: .transfer, fromAmount: 75.0, toAmount: 75.0, fromAccountId: "account-1", toAccountId: "account-2", date: today)
        ]
        createSUT(selectedAccountId: "account-1")
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then
        let sections = sut.sections
        XCTAssertEqual(sections.count, 1)
        XCTAssertEqual(sections.first?.dayTotal, -25.0, "Section total should include transfer: -50 + 100 - 75 = -25")
    }

    func testSections_MultiCurrency_ConvertsToDefault() async {
        // Given
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "usd-account", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "eur-account", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "icon", color: "#00FF00")
        ]
        mockGetCategories.categories = []
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 110.0, toAmount: 0, fromAccountId: "eur-account", toAccountId: "", date: today),  // -110 EUR = -100 USD
            Transaction(id: "2", type: .income, fromAmount: 0, toAmount: 50.0, fromAccountId: "", toAccountId: "usd-account", date: today)      // 50 USD
        ]
        createSUT(selectedAccountId: nil)
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then
        let sections = sut.sections
        XCTAssertEqual(sections.count, 1)
        XCTAssertEqual(sections.first?.dayTotal ?? 0, -50.0, "Section total in USD: -100 + 50 = -50")
    }

    // MARK: - Period Filtering Tests

    func testFilterTransactions_ByDay() async {
        // Given
        let today = Date()
        let calendar = Calendar.current
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!

        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 50.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today),
            Transaction(id: "2", type: .expense, fromAmount: 30.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: yesterday)
        ]
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then - the load uses a date predicate, the mock filters to today only
        XCTAssertEqual(sut.transactions.count, 1, "Should only show today's transaction")
        XCTAssertEqual(sut.transactions.first?.id, "1")
    }

    // MARK: - Edge Cases

    func testNetAmount_EmptyTransactions() async {
        // Given
        mockGetAccounts.accounts = []
        mockGetTransactions.transactionsToReturn = []
        createSUT(selectedAccountId: nil)
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then
        XCTAssertEqual(sut.netAmount, 0.0)
    }

    func testNetAmount_ZeroAmountTransactions() async {
        // Given
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 0.0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: Date()),
            Transaction(id: "2", type: .income, fromAmount: 0.0, toAmount: 0.0, fromAccountId: "", toAccountId: "account-1", date: Date())
        ]
        createSUT(selectedAccountId: nil)
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then
        XCTAssertEqual(sut.netAmount, 0.0)
    }

    // MARK: - Drafts

    func testDraftTransactions_LoadedSeparatelyFromPosted() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetCategories.categories = []
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "posted-1", type: .expense, fromAmount: 10, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: false)
        ]
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 99, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: true)
        ]
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { !self.sut.isLoading && !self.sut.draftTransactions.isEmpty }

        XCTAssertEqual(sut.transactions.map(\.id), ["posted-1"])
        XCTAssertEqual(sut.draftTransactions.map(\.id), ["draft-1"])
    }

    func testNetAmount_ExcludesDraftsEvenWithLargeDraftAmount() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "posted-1", type: .expense, fromAmount: 50, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: false)
        ]
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 99_999, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: true)
        ]
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { !self.sut.isLoading && !self.sut.draftTransactions.isEmpty }

        XCTAssertEqual(sut.netAmount, -50)
    }

    func testDraftSection_isDraftSectionAndTitle() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetCategories.categories = []
        mockGetTransactions.transactionsToReturn = [
        ]
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 5, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: true)
        ]
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { !self.sut.isLoading && !self.sut.draftTransactions.isEmpty }

        guard let section = sut.draftSection else {
            XCTFail("expected draftSection")
            return
        }
        XCTAssertTrue(section.isDraftSection)
        XCTAssertEqual(section.dayTotal, 0)
        XCTAssertTrue(section.formattedDayTotal.isEmpty)
        XCTAssertEqual(section.rowViewModels.count, 1)
    }

    func testConfirmDraft_ValidExpense_ReturnsConfirmedAndUpdates() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetCategories.categories = []
        let draft = Transaction(id: "draft-1", type: .expense, fromAmount: 25, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: true)
        mockDrafts.drafts = [draft]
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { !self.sut.isLoading && !self.sut.draftTransactions.isEmpty }

        let result = await sut.confirmDraft(id: "draft-1")

        XCTAssertEqual(result, .confirmed)
        guard let confirmed = mockDrafts.confirmed.first else {
            XCTFail("expected one confirmed draft")
            return
        }
        XCTAssertEqual(mockDrafts.confirmed.count, 1)
        XCTAssertFalse(confirmed.isDraft)
        XCTAssertEqual(confirmed.id, "draft-1")
    }

    func testConfirmDraft_DaysLater_KeepsTheDraftsDate() async throws {
        let created = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -3, to: Date()))
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetCategories.categories = []
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 25, fromAccountId: "account-1", date: created, isDraft: true)
        ]
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(created))
        await waitUntil { !self.sut.isLoading && !self.sut.draftTransactions.isEmpty }

        _ = await sut.confirmDraft(id: "draft-1")

        XCTAssertEqual(mockDrafts.confirmed.first?.date, created, "lands on the day it was said, not the day it was confirmed")
    }

    func testConfirmDraft_InvalidZeroAmount_ReturnsNeedsEditing() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        let draft = Transaction(id: "draft-1", type: .expense, fromAmount: 0, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: true)
        mockDrafts.drafts = [draft]
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { !self.sut.isLoading && !self.sut.draftTransactions.isEmpty }

        let result = await sut.confirmDraft(id: "draft-1")

        XCTAssertEqual(result, .needsEditing(id: "draft-1"))
        XCTAssertTrue(mockDrafts.confirmed.isEmpty)
    }

    func testConfirmDraft_UnknownId_ReturnsUpdateFailed() async {
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = []
        createSUT(selectedAccountId: nil)
        try? await Task.sleep(nanoseconds: 250_000_000)

        let result = await sut.confirmDraft(id: "missing")

        XCTAssertEqual(result, .updateFailed)
    }

    // MARK: - Split rows

    func testMainList_MergesTheSplitPartsIntoOneRow() async throws {
        let today = Date()
        seedSplit(today: today)
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.listItems.count == 2 }

        let split = try XCTUnwrap(sut.listItems.first { $0.isSplit })
        XCTAssertEqual(split.transaction.id, "group-1", "a split row has the groupId as its id")
        XCTAssertEqual(split.transaction.fromAmount, 100)
        XCTAssertNil(split.transaction.categoryId)
        XCTAssertEqual(sut.listItems.first { !$0.isSplit }?.transaction.id, "standalone-1")
        let rows = sut.sections.flatMap(\.rowViewModels)
        XCTAssertEqual(rows.filter(\.isGroupTransaction).count, 1)
        XCTAssertEqual(rows.count, 2)
    }

    func testCategoryFilter_ShowsEachPartWithThatCategoryAsItsOwnRow() async {
        let today = Date()
        seedSplit(today: today)
        createSUT(selectedCategoryIds: ["cat-1"], initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.listItems.count == 2 }

        XCTAssertEqual(Set(sut.listItems.map(\.transaction.id)), ["child-1", "standalone-1"],
                       "the drill-down lists the part in its category, not the split's total")
        XCTAssertFalse(sut.listItems.contains(where: \.isSplit))
    }

    func testSearch_MatchingOnePartOnly_ShowsThatPartAlone() async throws {
        let today = Date()
        seedSplit(today: today)
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.listItems.count == 2 }

        sut.searchQuery = "60"

        await waitUntil { self.sut.filteredTransactions.map(\.id) == ["child-2"] }
        XCTAssertEqual(sut.listItems, [TransactionListItem(transaction: try XCTUnwrap(sut.filteredTransactions.first), isSplit: false)])
        XCTAssertEqual(sut.searchResultCount, 1)
    }

    func testSearch_MatchingEveryPart_ShowsTheSplitRow() async {
        let today = Date()
        seedSplit(today: today)
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.listItems.count == 2 }

        sut.searchQuery = "lunch"

        await waitUntil { self.sut.filteredTransactions.count == 2 }
        XCTAssertEqual(sut.listItems.map(\.transaction.id), ["group-1"])
        XCTAssertEqual(sut.listItems.first?.isSplit, true)
        XCTAssertEqual(sut.searchResultCount, 1)
    }

    func testDeleteTransaction_OnASplitRow_DeletesTheWholeGroup() async {
        let today = Date()
        seedSplit(today: today)
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.listItems.count == 2 }

        sut.deleteTransaction(id: "group-1")

        await waitUntil { self.mockDeleteTransaction.deletedGroupIds == ["group-1"] }
        XCTAssertTrue(mockDeleteTransaction.deletedIds.isEmpty)
    }

    func testDeleteTransaction_WithoutRestore_ShowsNoMessage() async {
        let today = Date()
        seedSplit(today: today)
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.listItems.count == 2 }

        sut.deleteTransaction(id: "group-1")

        await waitUntil { self.mockDeleteTransaction.deletedGroupIds == ["group-1"] }
        XCTAssertNil(sut.toast)
    }

    func testDeleteTransaction_OnASplitRow_UndoRestoresEveryPart() async throws {
        let restore = MockRestoreTransactionsUseCase()
        deps.restoreTransactions = restore
        let today = Date()
        seedSplit(today: today)
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.listItems.count == 2 }

        sut.deleteTransaction(id: "group-1")
        await waitUntil { self.sut.toast != nil }
        let toast = try XCTUnwrap(sut.toast)
        XCTAssertEqual(toast.message, Strings.Transactions.deleted)
        toast.action?()

        await waitUntil { !restore.restored.isEmpty }
        let parts = mockGetTransactions.transactionsToReturn.filter { $0.groupId == "group-1" }
        XCTAssertGreaterThan(parts.count, 1)
        XCTAssertEqual(Set(restore.restored[0].map(\.id)), Set(parts.map(\.id)))
    }

    func testUndo_WhenItFails_TracksItAndOffersUndoAgain() async throws {
        let restore = MockRestoreTransactionsUseCase()
        restore.error = MockRepeatError.failed
        deps.restoreTransactions = restore
        let recorder = deps.recorder
        let today = Date()
        seedSplit(today: today)
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.listItems.count == 2 }
        sut.deleteTransaction(id: "group-1")
        await waitUntil { self.sut.toast != nil }

        try XCTUnwrap(sut.toast).action?()

        await waitUntil { self.sut.toast?.message == Strings.Transactions.undoError }
        XCTAssertEqual(sut.toast?.actionTitle, Strings.Transactions.undo)
        XCTAssertEqual(recorder.errorMetadata, [["layer": "presentation", "entity_type": "transaction", "operation": "save"]])
    }

    func testDeleteTransaction_WhenItFails_OffersNoUndo() async {
        deps.restoreTransactions = MockRestoreTransactionsUseCase()
        let recorder = deps.recorder
        mockDeleteTransaction.error = MockRepeatError.failed
        let today = Date()
        seedSplit(today: today)
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.listItems.count == 2 }

        sut.deleteTransaction(id: "group-1")

        await waitUntil { !recorder.errorMetadata.isEmpty }
        XCTAssertNil(sut.toast)
    }

    func testDeleteTransaction_WhenItFails_LogsAndTracksIt() async {
        let today = Date()
        seedSplit(today: today)
        let recorder = deps.recorder
        mockDeleteTransaction.error = MockRepeatError.failed
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.listItems.count == 2 }

        sut.deleteTransaction(id: "group-1")

        // The reload after the attempt clears `error` again (as for any failed delete), so wait on the tracking.
        await waitUntil { !recorder.errorMetadata.isEmpty }
        XCTAssertEqual(recorder.errorMetadata, [["layer": "presentation", "entity_type": "transaction", "operation": "delete"]])
        XCTAssertTrue(mockDeleteTransaction.deletedGroupIds.isEmpty)
    }

    func testCategoryFilter_SeveralCategories_ShowsAllOfThemAndTheirDrafts() async {
        // Overview's "Show all transactions": a parent category and its subcategories.
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetCategories.categories = []
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "child-1", type: .expense, fromAmount: 40, toAmount: 0, fromAccountId: "account-1", toAccountId: "", categoryId: "cat-1", date: today, groupId: "group-1"),
            Transaction(id: "child-2", type: .expense, fromAmount: 60, toAmount: 0, fromAccountId: "account-1", toAccountId: "", categoryId: "cat-3", date: today, groupId: "group-1"),
            Transaction(id: "standalone-cat1", type: .expense, fromAmount: 25, toAmount: 0, fromAccountId: "account-1", toAccountId: "", categoryId: "cat-1", date: today),
            Transaction(id: "standalone-cat2", type: .expense, fromAmount: 7, toAmount: 0, fromAccountId: "account-1", toAccountId: "", categoryId: "cat-2", date: today),
            Transaction(id: "standalone-cat3", type: .expense, fromAmount: 9, toAmount: 0, fromAccountId: "account-1", toAccountId: "", categoryId: "cat-3", date: today)
        ]
        mockDrafts.drafts = [
            Transaction(id: "draft-cat2", type: .expense, fromAmount: 5, toAmount: 0, fromAccountId: "account-1", toAccountId: "", categoryId: "cat-2", date: today, isDraft: true),
            Transaction(id: "draft-cat3", type: .expense, fromAmount: 6, toAmount: 0, fromAccountId: "account-1", toAccountId: "", categoryId: "cat-3", date: today, isDraft: true)
        ]
        sut = TransactionsViewModel(
            deps: deps,
            selectedAccountId: nil,
            selectedCategoryIds: ["cat-1", "cat-2"],
            initialSelectedPeriod: .day(today)
        )
        activate()
        await waitUntil { !self.sut.isLoading && !self.sut.draftTransactions.isEmpty }

        XCTAssertEqual(Set(sut.transactions.map(\.id)), ["child-1", "standalone-cat1", "standalone-cat2"],
                       "Both categories' parts and standalone transactions, each its own row; no other categories")
        XCTAssertEqual(sut.draftTransactions.map(\.id), ["draft-cat2"], "Drafts are filtered by the same categories")
    }

    func testDeleteTransaction_OnADraft_DeletesTheDraftOnly() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 10, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: true)
        ]
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.sut.draftTransactions.count == 1 }

        sut.deleteTransaction(id: "draft-1")

        await waitUntil { self.sut.draftTransactions.isEmpty }
        XCTAssertEqual(mockDrafts.deletedIds, ["draft-1"])
        XCTAssertTrue(mockDeleteTransaction.deletedIds.isEmpty)
    }

    func testCancellingTheScreensTask_StopsFollowingChanges() async {
        let today = Date()
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { self.mockGetTransactions.predicatesPassed.count >= 1 }

        activation?.cancel()
        await activation?.value
        mockDrafts.drafts = [
            Transaction(id: "late", type: .expense, fromAmount: 5, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: true)
        ]
        mockDrafts.changes.send(mockDrafts.transactionDrafts)
        // Longer than the debounce: a subscription still alive would have reloaded by now.
        // swiftlint:disable:next test_fixed_sleep
        try? await Task.sleep(nanoseconds: 500_000_000)

        XCTAssertTrue(sut.draftTransactions.isEmpty)

        activate()

        await waitUntil { self.sut.draftTransactions.map(\.id) == ["late"] }
    }

    func testDraftArrivingWhileListIsOpen_ShowsUp() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { !self.sut.isLoading }
        XCTAssertTrue(sut.draftTransactions.isEmpty)

        // A Siri draft is saved while the list is open; every event on the drafts stream reloads them.
        mockDrafts.drafts = [
            Transaction(id: "siri-1", type: .expense, fromAmount: 5, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: true)
        ]
        mockDrafts.changes.send(mockDrafts.transactionDrafts)

        await waitUntil { self.sut.draftTransactions.map(\.id) == ["siri-1"] }
    }

    func testChangeDuringTheFirstLoad_IsShownAfterIt() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        let getTransactions = mockGetTransactions
        getTransactions.holdsCall = { _ in true }
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { getTransactions.heldCallCount == 1 }

        // Saved after the first load read the store.
        let added = Transaction(id: "new", type: .expense, fromAmount: 5, fromAccountId: "account-1", date: today)
        getTransactions.holdsCall = { _ in false }
        getTransactions.transactionsToReturn = [added]
        deps.observedTransactions.transactions = [added]
        getTransactions.releaseHeldCalls()

        await waitUntil { self.sut.transactions.map(\.id) == ["new"] }
    }

    func testConfirmDraft_UpdateThrows_SetsErrorAndReturnsUpdateFailed() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        let draft = Transaction(id: "draft-1", type: .expense, fromAmount: 10, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: true)
        mockDrafts.drafts = [draft]
        mockDrafts.confirmError = NSError(domain: "test", code: 1)
        createSUT(selectedAccountId: nil, initialSelectedPeriod: .day(today))
        await waitUntil { !self.sut.isLoading && !self.sut.draftTransactions.isEmpty }

        let result = await sut.confirmDraft(id: "draft-1")

        XCTAssertEqual(result, .updateFailed)
        XCTAssertNotNil(sut.error)
        XCTAssertEqual(deps.recorder.errorMetadata, [["layer": "presentation", "entity_type": "transaction", "operation": "save"]])
    }

    // MARK: - Refresh

    func testRefresh_LoadFails_SetsError() async {
        createSUT()
        await waitUntil { !self.sut.isLoading }
        mockGetTransactions.error = NSError(domain: "test", code: 1)

        await sut.refresh()

        XCTAssertNotNil(sut.error)
        XCTAssertFalse(sut.isLoading)
    }

    func testRefresh_Cancelled_KeepsTransactionsAndShowsNoError() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 10, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today)
        ]
        createSUT(initialSelectedPeriod: .day(today))
        await waitUntil { !self.sut.isLoading && self.sut.transactions.count == 1 }
        mockGetTransactions.error = CancellationError()

        await sut.refresh()

        XCTAssertNil(sut.error)
        XCTAssertFalse(sut.isLoading)
        XCTAssertEqual(sut.transactions.map(\.id), ["1"])
    }

    func testRefresh_DraftsLoadCancelled_KeepsDraftsAndShowsNoError() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 10, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: today, isDraft: true)
        ]
        createSUT(initialSelectedPeriod: .day(today))
        await waitUntil { !self.sut.isLoading && self.sut.draftTransactions.count == 1 }
        mockDrafts.loadError = CancellationError()

        await sut.refresh()

        XCTAssertNil(sut.error)
        XCTAssertFalse(sut.isLoading)
        XCTAssertEqual(sut.draftTransactions.map(\.id), ["draft-1"])
    }

    // MARK: - Periods

    func testPeriodMenuOffersWeekCustomAndAllTime() {
        createSUT()
        XCTAssertEqual(sut.dateSwitcherViewModel.availablePeriods, [.day, .week, .month, .year, .custom, .allTime])
    }

    func testAllTime_ListsEveryTransactionAndTitlesTheBounds() async {
        let calendar = Calendar.current
        let first = calendar.date(from: DateComponents(year: 2022, month: 1, day: 3, hour: 9))!
        let latest = calendar.date(byAdding: .day, value: 30, to: Date())!
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "old", type: .expense, fromAmount: 10, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: first),
            Transaction(id: "future", type: .expense, fromAmount: 5, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: latest)
        ]
        mockGetDateBounds.boundsToReturn = DateInterval(start: first, end: latest)

        createSUT(initialSelectedPeriod: .allTime)
        await waitUntilLoaded(count: 2)

        XCTAssertTrue(
            mockGetTransactions.predicatesPassed.last?.contains(.dateInRange(from: .distantPast, to: .distantFuture)) ?? false,
            "no date limit"
        )
        await waitUntil { self.sut.dateSwitcherViewModel.formattedDate == "Jan 3, 2022 – \(self.appDateFormatter.string(fromDay: latest))" }
        XCTAssertFalse(sut.dateSwitcherViewModel.showsArrows)
    }

    func testAllTime_RefreshPicksUpNewBounds() async {
        let calendar = Calendar.current
        let first = calendar.date(from: DateComponents(year: 2022, month: 1, day: 3, hour: 9))!
        createSUT(initialSelectedPeriod: .allTime)
        await waitUntil { self.mockGetDateBounds.predicatesPassed.count == 1 }
        XCTAssertEqual(sut.dateSwitcherViewModel.formattedDate, DatePeriod.allTime.localizedName, "no transactions yet")

        mockGetDateBounds.boundsToReturn = DateInterval(start: first, end: first)
        await sut.refresh()

        XCTAssertEqual(
            sut.dateSwitcherViewModel.formattedDate,
            "Jan 3, 2022 – \(appDateFormatter.string(fromDay: Date()))"
        )
    }

    func testAllTime_BoundsFailureShowsTheLoadErrorAndAllTimeTitle() async {
        let first = Calendar.current.date(from: DateComponents(year: 2022, month: 1, day: 3, hour: 9))!
        mockGetDateBounds.boundsToReturn = DateInterval(start: first, end: first)
        createSUT(initialSelectedPeriod: .allTime)
        await waitUntil { self.sut.dateSwitcherViewModel.formattedDate.hasPrefix("Jan 3, 2022") }

        mockGetDateBounds.errorToThrow = NSError(domain: "test", code: 1)
        await sut.refresh()

        XCTAssertNotNil(sut.error)
        XCTAssertTrue(sut.transactions.isEmpty)
        XCTAssertEqual(sut.dateSwitcherViewModel.formattedDate, DatePeriod.allTime.localizedName, "no stale range from the earlier load")
    }

    func testAllTime_BoundsFollowTheListFilters() async {
        createSUT(selectedAccountId: "account-1", initialSelectedPeriod: .allTime)
        await waitUntil { self.mockGetDateBounds.predicatesPassed.count == 1 }

        let predicates = mockGetDateBounds.predicatesPassed.last ?? []
        XCTAssertTrue(predicates.contains(.accountId("account-1")))
        XCTAssertTrue(predicates.contains(.isDraft(false)))
    }

    func testWeekLoadsTheWeekOfTheFirstWeekdaySetting() async {
        appCalendar.setFirstWeekday(.sunday)
        let wednesday = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 28, hour: 12))!

        createSUT(initialSelectedPeriod: .week(wednesday))

        let (start, end) = weekRange(containing: wednesday, firstWeekday: 1)
        XCTAssertEqual(Calendar.current.component(.weekday, from: start), 1)
        await waitUntil {
            self.mockGetTransactions.predicatesPassed.last?.contains(.dateInRange(from: start, to: end)) ?? false
        }
    }

    func testChangingTheFirstWeekdayReloadsTheCurrentWeek() async {
        appCalendar.setFirstWeekday(.monday)
        createSUT()
        await waitUntil { self.mockGetTransactions.predicatesPassed.count >= 1 }
        sut.dateSwitcherViewModel.selectPeriodType(.week)
        let monday = weekRange(containing: Date(), firstWeekday: 2)
        await waitUntil {
            self.mockGetTransactions.predicatesPassed.last?.contains(.dateInRange(from: monday.0, to: monday.1)) ?? false
        }

        appCalendar.setFirstWeekday(.saturday)

        let saturday = weekRange(containing: Date(), firstWeekday: 7)
        await waitUntil {
            self.mockGetTransactions.predicatesPassed.last?.contains(.dateInRange(from: saturday.0, to: saturday.1)) ?? false
        }
        XCTAssertTrue(sut.dateSwitcherViewModel.selectedPeriod.dateRange(calendar: appCalendar.calendar).0 <= Date())
    }

    func testFirstWeekdayChangedWhileCovered_RebasesTheWeekOnReturn() async {
        appCalendar.setFirstWeekday(.monday)
        let mondayWeek = SelectedPeriod.containing(Date(), kind: .week, calendar: appCalendar.calendar)
        createSUT(initialSelectedPeriod: mondayWeek)
        await waitUntil { self.mockGetTransactions.predicatesPassed.count >= 1 && !self.sut.isLoading }
        XCTAssertEqual(sut.dateSwitcherViewModel.selectedPeriod, mondayWeek)
        activation?.cancel()
        await activation?.value

        appCalendar.setFirstWeekday(.saturday)
        XCTAssertEqual(sut.selectedPeriod, mondayWeek, "nothing follows the calendar while covered")
        activate()

        let saturdayWeek = SelectedPeriod.containing(Date(), kind: .week, calendar: appCalendar.calendar)
        await waitUntil { self.sut.selectedPeriod == saturdayWeek }
        let saturday = weekRange(containing: Date(), firstWeekday: 7)
        await waitUntil {
            self.mockGetTransactions.predicatesPassed.last?.contains(.dateInRange(from: saturday.0, to: saturday.1)) ?? false
        }
    }

    func testOtherPeriodsDontAskForBounds() async {
        createSUT(initialSelectedPeriod: .month(10, year: 2026))
        await waitUntil { self.mockGetTransactions.predicatesPassed.count >= 1 }
        await sut.refresh()

        XCTAssertTrue(mockGetDateBounds.predicatesPassed.isEmpty)
    }

    func testCustomPeriodLoadsItsWholeDays() async {
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(year: 2026, month: 10, day: 1))!
        let end = calendar.date(from: DateComponents(year: 2026, month: 10, day: 15))!
        createSUT(initialSelectedPeriod: .month(10, year: 2026))
        await waitUntil { self.mockGetTransactions.predicatesPassed.count >= 1 }

        sut.dateSwitcherViewModel.selectCustom(start: start, end: end)

        let lastMoment = calendar.date(from: DateComponents(year: 2026, month: 10, day: 16))!.addingTimeInterval(-1)
        await waitUntil {
            self.mockGetTransactions.predicatesPassed.last?.contains(.dateInRange(from: start, to: lastMoment)) ?? false
        }
    }

    // MARK: - Date Format

    func testDateFormatChange_ReformatsSectionHeadersAndDateSwitcher() async {
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 15, hour: 12))!
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 10, toAmount: 0, fromAccountId: "account-1", toAccountId: "", date: day)
        ]
        createSUT(initialSelectedPeriod: .day(day))
        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(sut.sections.first?.formattedDate, "Jan 15, 2026")
        XCTAssertEqual(sut.dateSwitcherViewModel.formattedDate, "Jan 15, 2026")

        let sectionsChanged = expectation(description: "a view reading the cached sections is told")
        withObservationTracking {
            _ = sut.sections
        } onChange: {
            sectionsChanged.fulfill()
        }
        appDateFormatter.setFormat(.iso)

        await fulfillment(of: [sectionsChanged], timeout: 2)
        await waitUntil { self.sut.sections.first?.formattedDate == "2026-01-15" }
        XCTAssertEqual(sut.sections.first?.formattedDate, "2026-01-15")
        XCTAssertEqual(sut.dateSwitcherViewModel.formattedDate, "2026-01-15")
    }

    func testSectionHeader_UsesFormatDayOnlyForOlderDates() {
        let older = Calendar.current.date(byAdding: .day, value: -5, to: Date())!
        var formatted: [Date] = []
        let formatDay: (Date) -> String = { formatted.append($0); return "formatted" }

        let olderSection = TransactionSectionViewModel(
            date: older, rowViewModels: [], totalAmount: 0, currencyCode: "USD", formatDay: formatDay
        )
        _ = TransactionSectionViewModel(
            date: Date(), rowViewModels: [], totalAmount: 0, currencyCode: "USD", formatDay: formatDay
        )

        XCTAssertEqual(olderSection.formattedDate, "formatted")
        XCTAssertEqual(formatted, [older])
    }

    // MARK: - Search (B3 conservative search)

    func testSearch_EmptyQuery_ShowsAllAndNoSearchState() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        XCTAssertFalse(sut.hasSearchQuery)
        XCTAssertEqual(sut.filteredTransactions.count, 3)
        XCTAssertNotNil(sut.draftSection)
    }

    func testSearch_IgnoresCaseAndAccents() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        sut.searchQuery = "CAFE"

        await waitUntil { self.sut.filteredTransactions.map(\.id) == ["coffee"] }
    }

    func testSearch_MatchesNotesCategoryAccountAndAmount() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        sut.searchQuery = "beans"
        await waitUntil { self.sut.filteredTransactions.map(\.id) == ["beans"] }
        sut.searchQuery = "drink"
        await waitUntil { self.sut.filteredTransactions.map(\.id) == ["coffee"] }
        sut.searchQuery = "savings"
        await waitUntil { self.sut.filteredTransactions.map(\.id) == ["salary"] }
        sut.searchQuery = "12.99"
        await waitUntil { self.sut.filteredTransactions.map(\.id) == ["beans"] }
        XCTAssertTrue(mockGetTransactions.lastPredicatesContainText("12.99"), "the store runs the search")
    }

    func testSearch_WhenTheStoreFails_KeepsWhatIsShownInsteadOfShowingNoResults() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        await waitUntilLoaded(count: 3)
        sut.searchQuery = "beans"
        await sut.searchTask?.value

        mockGetTransactions.error = NSError(domain: "store", code: 1)
        sut.searchQuery = "salary"
        await sut.searchTask?.value // the failed search has been handled

        XCTAssertTrue(mockGetTransactions.lastPredicatesContainText("salary"), "the failing search ran")
        XCTAssertEqual(sut.filteredTransactions.map(\.id), ["beans"], "a failed search doesn't pretend nothing matched")
        XCTAssertEqual(sut.expensesAmount, -12.99, "the totals stay with the results shown")
        XCTAssertNil(sut.error)
    }

    func testSearch_Cancelled_KeepsTheResultsAndShowsNoError() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        await waitUntilLoaded(count: 3)
        sut.searchQuery = "beans"
        await sut.searchTask?.value

        mockGetTransactions.error = CancellationError()
        sut.searchQuery = "salary"
        await sut.searchTask?.value

        XCTAssertEqual(sut.filteredTransactions.map(\.id), ["beans"])
        XCTAssertEqual(sut.expensesAmount, -12.99)
        XCTAssertNil(sut.error)
    }

    func testSearch_LateResultOfAReplacedQuery_DoesNotOverwriteTheNewerOne() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        await waitUntilLoaded(count: 3)
        mockGetTransactions.holdsCall = { $0.contains(.text("beans")) }
        sut.searchQuery = "beans"
        let staleSearch = sut.searchTask
        await waitUntil { self.mockGetTransactions.heldCallCount == 1 }

        sut.searchQuery = "salary"
        await sut.searchTask?.value
        mockGetTransactions.releaseHeldCalls()
        await staleSearch?.value

        XCTAssertEqual(sut.filteredTransactions.map(\.id), ["salary"])
        XCTAssertEqual(sut.incomeAmount, 2500)
        XCTAssertEqual(sut.expensesAmount, .zero)
    }

    func testSearch_ClearingTheQuery_RestoresTheListAndALateSearchDoesNotRefillIt() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        await waitUntilLoaded(count: 3)
        mockGetTransactions.holdsCall = { $0.contains(.text("beans")) }
        sut.searchQuery = "beans"
        let pendingSearch = sut.searchTask
        await waitUntil { self.mockGetTransactions.heldCallCount == 1 }

        sut.searchQuery = ""
        XCTAssertEqual(sut.filteredTransactions.count, 3)
        mockGetTransactions.releaseHeldCalls()
        await pendingSearch?.value

        XCTAssertFalse(sut.hasSearchQuery)
        XCTAssertEqual(sut.filteredTransactions.count, 3, "the cleared query's search came back too late to show")
        XCTAssertEqual(sut.incomeAmount, 2500)
        XCTAssertEqual(sut.expensesAmount, -17.49)
    }

    func testReload_WhileSearching_RefetchesWithTheNewPeriodAndTheQuery() async {
        let today = Date()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!
        seedSearchData(today: today)
        mockGetTransactions.transactionsToReturn.append(
            Transaction(id: "old-coffee", type: .expense, fromAmount: 3, fromAccountId: "checking", description: "Coffee", date: yesterday)
        )
        createSUT(initialSelectedPeriod: .day(today))
        await waitUntilLoaded(count: 3)
        sut.searchQuery = "coffee"
        await sut.searchTask?.value
        XCTAssertEqual(sut.filteredTransactions.map(\.id), ["beans"])

        sut.dateSwitcherViewModel.selectedPeriod = .day(yesterday)
        await sut.loadTask?.value

        let (start, end) = SelectedPeriod.day(yesterday).dateRange()
        let lastPredicates = mockGetTransactions.predicatesPassed.last ?? []
        XCTAssertTrue(lastPredicates.contains(.dateInRange(from: start, to: end)), "the new period")
        XCTAssertTrue(lastPredicates.contains(.text("coffee")), "the same query")
        XCTAssertEqual(mockGetSummary.calls.last?.predicates, lastPredicates, "the totals follow the same query")
        XCTAssertEqual(sut.filteredTransactions.map(\.id), ["old-coffee"])
        XCTAssertEqual(sut.expensesAmount, -3)
    }

    func testLoad_LateResultForAnEarlierPeriod_DoesNotOverwriteTheNewerOne() async {
        let today = Date()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!
        seedSearchData(today: today)
        mockGetTransactions.transactionsToReturn.append(
            Transaction(id: "old", type: .expense, fromAmount: 30, fromAccountId: "checking", date: yesterday)
        )
        let (start, end) = SelectedPeriod.day(yesterday).dateRange()
        createSUT(initialSelectedPeriod: .day(today))
        await waitUntilLoaded(count: 3)
        mockGetTransactions.holdsCall = { $0.contains(.dateInRange(from: start, to: end)) }

        sut.dateSwitcherViewModel.selectedPeriod = .day(yesterday)
        let staleLoad = sut.loadTask
        await waitUntil { self.mockGetTransactions.heldCallCount == 1 }
        sut.dateSwitcherViewModel.selectedPeriod = .day(today)
        await sut.loadTask?.value
        mockGetTransactions.releaseHeldCalls()
        await staleLoad?.value

        XCTAssertEqual(Set(sut.transactions.map(\.id)), ["coffee", "beans", "salary"])
        XCTAssertEqual(sut.incomeAmount, 2500)
        XCTAssertEqual(sut.expensesAmount, -17.49)
        XCTAssertFalse(sut.isLoading)
        XCTAssertNil(sut.error)
    }

    func testSearch_TrimsWhitespaceOnlyQuery() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        sut.searchQuery = "   "

        XCTAssertFalse(sut.hasSearchQuery)
        XCTAssertEqual(sut.filteredTransactions.count, 3)
    }

    func testSearch_ResultCountAndTotalsFollowTheQuery() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        sut.searchQuery = "coffee"
        await waitUntil { self.sut.searchResultCount == 1 }

        // "Café Nero" doesn't contain "coffee"; the beans' note does. Drafts never match.
        XCTAssertTrue(sut.hasSearchQuery)
        XCTAssertEqual(sut.searchResultCount, 1)
        XCTAssertEqual(sut.netAmount, -12.99)
        XCTAssertEqual(sut.expensesAmount, -12.99)
        XCTAssertEqual(sut.incomeAmount, .zero)
        XCTAssertNil(sut.draftSection, "drafts are hidden while a query is entered")
    }

    func testSearch_NoMatches_ReturnsZeroResults() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        sut.searchQuery = "plumber"

        await waitUntil { self.sut.searchResultCount == 0 }
        XCTAssertEqual(sut.netAmount, .zero)
        XCTAssertTrue(sut.sections.isEmpty)
    }

    func testStartAndEndSearch() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        sut.startSearch()
        sut.searchQuery = "salary"
        XCTAssertTrue(sut.isSearchActive)

        sut.endSearch()

        XCTAssertFalse(sut.isSearchActive)
        XCTAssertEqual(sut.searchQuery, "")
        XCTAssertEqual(sut.filteredTransactions.count, 3)
    }

    // MARK: - Totals (the store's summary)

    func testTotals_ComeFromTheStoreSummaryOfTheList_ConvertedToTheDefaultCurrency() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "usd-account", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 1, fromAccountId: "usd-account", date: today)
        ]
        mockGetSummary.summaryToReturn = TransactionSummary(count: 9, totals: [
            .init(currencyCode: nil, income: 7, expense: .zero),
            .init(currencyCode: "EUR", income: .zero, expense: 110),
            .init(currencyCode: "USD", income: 30, expense: 5)
        ])
        createSUT(initialSelectedPeriod: .day(today))
        await waitUntilLoaded(count: 1)

        XCTAssertEqual(sut.incomeAmount, 37, "30 USD + 7 in an account that's gone, counted as USD")
        XCTAssertEqual(sut.expensesAmount, -105, "5 USD + 110 EUR at 1.1")
        XCTAssertEqual(sut.netAmount, -68)
        XCTAssertEqual(mockGetSummary.calls.last?.predicates, mockGetTransactions.predicatesPassed.last, "the list's predicates")
        XCTAssertEqual(mockGetSummary.calls.last.map { $0.accountId }, .some(nil))
    }

    func testTotals_OnAnAccountsList_AreRelativeToItAndNotConverted() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "eur-account", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "icon", color: "#00FF00")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "1", type: .expense, fromAmount: 1, fromAccountId: "eur-account", date: today)
        ]
        mockGetSummary.summaryToReturn = TransactionSummary(count: 1, totals: [
            .init(currencyCode: "EUR", income: 50, expense: 20)
        ])
        createSUT(selectedAccountId: "eur-account", initialSelectedPeriod: .day(today))
        await waitUntilLoaded(count: 1)

        XCTAssertEqual(mockGetSummary.calls.last?.accountId, "eur-account")
        XCTAssertEqual(sut.summaryCurrencyCode, "EUR")
        XCTAssertEqual(sut.incomeAmount, 50)
        XCTAssertEqual(sut.expensesAmount, -20)
    }

    func testTotals_LegacyTransferWithoutReceivedAmount_AddsTheSentAmountToTheReceivingAccount() async {
        let today = Date()
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "account-2", name: "USD Savings", type: .cash, currencyCode: "USD", icon: "icon", color: "#00FF00")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "legacy", type: .transfer, fromAmount: 40, toAmount: 0, fromAccountId: "account-1", toAccountId: "account-2", date: today)
        ]
        createSUT(selectedAccountId: "account-2", initialSelectedPeriod: .day(today))
        await waitUntilLoaded(count: 1)

        XCTAssertEqual(sut.incomeAmount, 40, "the store's rule: no stored received amount means the sent amount arrived")
    }

    func testTotals_WhileSearching_ComeFromTheSearchSummary() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        await waitUntilLoaded(count: 3)

        sut.searchQuery = "salary"
        await sut.searchTask?.value

        XCTAssertTrue(mockGetSummary.calls.last?.predicates.contains(.text("salary")) ?? false)
        XCTAssertEqual(sut.incomeAmount, 2500)
        XCTAssertEqual(sut.expensesAmount, .zero)
    }

    func testIncomeAndExpenses_SplitTheNetTotal() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        XCTAssertEqual(sut.incomeAmount, 2500)
        XCTAssertEqual(sut.expensesAmount, -17.49)
        XCTAssertEqual(sut.netAmount, sut.incomeAmount + sut.expensesAmount)
        XCTAssertEqual(sut.summaryCurrencyCode, "USD")
    }

    // MARK: - Rows and day totals (Calm Native)

    func testRows_SubtitleAndKind() async {
        let today = Date()
        seedSearchData(today: today)
        mockGetTransactions.transactionsToReturn.append(
            Transaction(id: "transfer", type: .transfer, fromAmount: 200, toAmount: 200, fromAccountId: "checking", toAccountId: "savings", date: today)
        )
        createSUT(initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        let rows = Dictionary(uniqueKeysWithValues: sut.sections.flatMap(\.rowViewModels).map { ($0.id, $0) })
        XCTAssertEqual(rows["coffee"]?.listSubtitle, "Food & Drink \u{00B7} Chase Checking")
        XCTAssertEqual(rows["coffee"]?.moneyKind, .expense)
        XCTAssertEqual(rows["coffee"]?.formattedMagnitude, CurrencyFormatter.format(amount: Decimal(string: "4.5")!, currencyCode: "USD"))
        XCTAssertEqual(rows["beans"]?.listSubtitle, "Chase Checking", "no category: account only")
        XCTAssertEqual(rows["salary"]?.moneyKind, .income)
        XCTAssertEqual(rows["transfer"]?.moneyKind, .transfer)
        XCTAssertEqual(rows["transfer"]?.listSubtitle, "Chase Checking \u{2192} Savings")
    }

    func testRows_AccountList_TransferDirectionAndNoRepeatedAccount() async {
        let today = Date()
        seedSearchData(today: today)
        mockGetTransactions.transactionsToReturn.append(
            Transaction(id: "transfer", type: .transfer, fromAmount: 200, toAmount: 200, fromAccountId: "checking", toAccountId: "savings", date: today)
        )
        createSUT(selectedAccountId: "checking", initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        let rows = Dictionary(uniqueKeysWithValues: sut.sections.flatMap(\.rowViewModels).map { ($0.id, $0) })
        XCTAssertEqual(rows["transfer"]?.moneyKind, .expense, "money out of the selected account")
        XCTAssertEqual(rows["transfer"]?.listSubtitle, "Savings", "the other side of the transfer")
        XCTAssertEqual(rows["coffee"]?.listSubtitle, "Food & Drink", "the account isn't repeated on its own list")
    }

    func testDayTotal_UsesTypographicSigns() async {
        let today = Date()
        seedSearchData(today: today)
        createSUT(initialSelectedPeriod: .day(today))
        try? await Task.sleep(nanoseconds: 250_000_000)

        let usd = { (value: String) in CurrencyFormatter.format(amount: Decimal(string: value)!, currencyCode: "USD") }
        XCTAssertEqual(sut.sections.first?.formattedDayTotal, "+" + usd("2482.51"))

        sut.searchQuery = "coffee"
        await waitUntil { self.sut.sections.first?.formattedDayTotal == "\u{2212}" + usd("12.99") }
    }
}

// MARK: - Private Methods

private extension TransactionsViewModelTests {
    func createSUT(
        selectedAccountId: String? = nil,
        selectedCategoryIds: Set<String>? = nil,
        initialSelectedPeriod: SelectedPeriod? = nil
    ) {
        sut = TransactionsViewModel(
            deps: deps,
            selectedAccountId: selectedAccountId,
            selectedCategoryIds: selectedCategoryIds,
            initialSelectedPeriod: initialSelectedPeriod
        )
        activate()
    }

    func activate() {
        let model = sut!
        activation = Task { await model.activate() }
    }

    /// A split of 40 + 60 (cat-1, cat-2) described "Lunch", and a standalone 25 in cat-1.
    func seedSplit(today: Date) {
        mockGetAccounts.accounts = [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000")
        ]
        mockGetCategories.categories = []
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "child-1", type: .expense, fromAmount: 40, fromAccountId: "account-1", categoryId: "cat-1", description: "Lunch", date: today, groupId: "group-1", createdAt: Date(timeIntervalSince1970: 1)),
            Transaction(id: "child-2", type: .expense, fromAmount: 60, fromAccountId: "account-1", categoryId: "cat-2", description: "Lunch", date: today, groupId: "group-1", createdAt: Date(timeIntervalSince1970: 2)),
            Transaction(id: "standalone-1", type: .expense, fromAmount: 25, fromAccountId: "account-1", categoryId: "cat-1", date: today)
        ]
    }

    func seedSearchData(today: Date = Date()) {
        mockGetAccounts.accounts = [
            Account(id: "checking", name: "Chase Checking", type: .cash, currencyCode: "USD", icon: "icon", color: "#FF0000"),
            Account(id: "savings", name: "Savings", type: .cash, currencyCode: "USD", icon: "icon", color: "#00FF00")
        ]
        mockGetCategories.categories = [
            SpendingCategory(id: "food", name: "Food & Drink", parentCategoryId: nil, icon: "cup")
        ]
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "coffee", type: .expense, fromAmount: 4.5, fromAccountId: "checking", categoryId: "food", description: "Café Nero", date: today),
            Transaction(id: "beans", type: .expense, fromAmount: 12.99, fromAccountId: "checking", description: "Groceries", notes: "coffee beans", date: today),
            Transaction(id: "salary", type: .income, fromAmount: 0, toAmount: 2500, fromAccountId: "", toAccountId: "savings", description: "Salary", date: today)
        ]
        mockDrafts.drafts = [
            Transaction(id: "draft", type: .expense, fromAmount: 7, fromAccountId: "checking", description: "Coffee draft", date: today, isDraft: true)
        ]
        mockGetTransactions.namesById = ["checking": "Chase Checking", "savings": "Savings", "food": "Food & Drink"]
    }

    /// The first and last moment of the week around `date` when weeks start on `firstWeekday`.
    func weekRange(containing date: Date, firstWeekday: Int) -> (Date, Date) {
        var calendar = Calendar.current
        calendar.firstWeekday = firstWeekday
        let week = calendar.dateInterval(of: .weekOfYear, for: date)!
        return (week.start, week.end.addingTimeInterval(-1))
    }

    /// Waits until the initial load has shown `count` transactions and finished.
    func waitUntilLoaded(count: Int) async {
        await waitUntil { !self.sut.isLoading && self.sut.transactions.count == count }
    }
}
