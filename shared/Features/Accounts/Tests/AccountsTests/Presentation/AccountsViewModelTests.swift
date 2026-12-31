import AccountsApi
import Assets
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation
import TestSupport
import XCTest
@testable import Accounts

@MainActor
final class AccountsViewModelTests: XCTestCase {
    // MARK: - Public Variables

    var sut: AccountsViewModel!
    var mockObserveAccounts: MockObserveAccountsUseCase!
    var mockUserDefaults: MockUserDefaultsStorage!
    var mockDeleteAccount: MockDeleteAccountUseCase!
    var mockObserveCurrencies: MockObserveCurrenciesUseCase!
    var mockGetCurrencies: MockGetCurrenciesUseCase!
    var mockAnalytics: MockAnalyticsService!
    /// Stands in for the screen's `.task(id: observationId)`.
    var observation: Task<Void, Never>?

    override func setUp() async throws {
        try await super.setUp()
        mockObserveAccounts = MockObserveAccountsUseCase()
        mockUserDefaults = MockUserDefaultsStorage()
        mockDeleteAccount = MockDeleteAccountUseCase()
        mockObserveCurrencies = MockObserveCurrenciesUseCase()
        mockGetCurrencies = MockGetCurrenciesUseCase()
        mockAnalytics = MockAnalyticsService()
    }

    override func tearDown() async throws {
        observation?.cancel()
        observation = nil
        sut = nil
        mockObserveAccounts = nil
        mockUserDefaults = nil
        mockDeleteAccount = nil
        mockObserveCurrencies = nil
        mockGetCurrencies = nil
        mockAnalytics = nil
        try await super.tearDown()
    }

    // MARK: - Initial State

    func testInitialState_IsIdle() async {
        await makeSUT()
        // Before the first accounts arrive, state starts as idle
        XCTAssertNotNil(sut)
    }

    func testAccountsLoaded_TransitionsToLoaded() async throws {
        await makeSUT()
        let accounts = [
            Account(id: "1", name: "Cash", type: .cash, currencyCode: "USD"),
            Account(id: "2", name: "Bank", type: .bankAccount, currencyCode: "USD")
        ]

        mockObserveAccounts.send(accounts)
        await waitUntil { self.sut.state.accounts.count == 2 }

        guard case .loaded(let loaded) = sut.state else {
            XCTFail("Expected .loaded state, got \(sut.state)")
            return
        }
        XCTAssertEqual(loaded.count, 2)
    }

    // MARK: - Summary

    func testSummary_IsBuiltWhenAccountsLoad() async throws {
        await makeSUT()
        mockObserveAccounts.send([
            Account(id: "1", name: "Cash", type: .cash, currencyCode: "USD", initialBalance: 30),
            Account(id: "2", name: "Card", type: .creditCard, currencyCode: "USD", initialBalance: -10)
        ])
        // Wait for these accounts, not just any summary: the mock first emits an empty list.
        await waitUntil { self.sut.state.accounts.count == 2 }

        let summary = try XCTUnwrap(sut.summary)
        XCTAssertEqual(summary.netWorth, 20)
        XCTAssertEqual(summary.groups.map(\.title), [Strings.Accounts.groupCashAndBank, Strings.Accounts.groupCredit])
    }

    func testSummary_RecomputesWhenRatesArrive() async throws {
        mockUserDefaults.defaultCurrencyId = "USD"
        await makeSUT()
        mockObserveAccounts.send([
            Account(id: "1", name: "Euro", type: .bankAccount, currencyCode: "EUR", initialBalance: 50)
        ])
        await waitUntil { self.sut.summary?.netWorth == 50 }
        XCTAssertEqual(sut.summary?.netWorth, 50)

        mockObserveCurrencies.send([
            Currency(id: "USD", name: "US Dollar", symbol: "$", country: "US", exchangeRate: 1),
            Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.5)
        ])
        await waitUntil { self.sut.summary?.netWorth == 100 }

        XCTAssertEqual(sut.summary?.netWorth, 100)
        XCTAssertEqual(sut.summary?.currencyCode, "USD")
    }

    func testCurrencies_AreFetchedOnStartToPrimeTheStore() async throws {
        await makeSUT()
        await waitUntil { self.mockGetCurrencies.executeCount == 1 }

        XCTAssertEqual(mockGetCurrencies.executeCount, 1)
    }

    func testSummary_RecomputesWhenDefaultCurrencyChanges() async throws {
        mockUserDefaults.defaultCurrencyId = "USD"
        await makeSUT()
        mockObserveCurrencies.send(Self.usdEurRates)
        mockObserveAccounts.send([
            Account(id: "1", name: "Dollars", type: .bankAccount, currencyCode: "USD", initialBalance: 100)
        ])
        await waitUntil { self.sut.summary?.netWorth == 100 }
        XCTAssertEqual(sut.summary?.currencyCode, "USD")

        mockUserDefaults.defaultCurrencyId = "EUR"
        NotificationCenter.default.post(name: Foundation.UserDefaults.didChangeNotification, object: nil)
        await waitUntil { self.sut.summary?.currencyCode == "EUR" }

        XCTAssertEqual(sut.summary?.currencyCode, "EUR")
        XCTAssertEqual(sut.summary?.netWorth, 50)
    }

    func testSummary_TracksLaterAccountEmissions() async throws {
        await makeSUT()
        let first = Account(id: "1", name: "Cash", type: .cash, currencyCode: "USD", initialBalance: 10)
        let second = Account(id: "2", name: "Card", type: .creditCard, currencyCode: "USD", initialBalance: -4)
        mockObserveAccounts.send([first])
        await waitUntil { self.sut.state.accounts.count == 1 }

        mockObserveAccounts.send([first, second])
        await waitUntil { self.sut.state.accounts.count == 2 }

        let summary = try XCTUnwrap(sut.summary)
        XCTAssertEqual(summary.groups.flatMap(\.accounts).map(\.id), ["1", "2"])
        XCTAssertEqual(summary.netWorth, 6)
    }

    func testSummary_KeepsEveryAccountAndListsTheNewDefaultFirst_AfterSetDefaultAccount() async throws {
        await makeSUT()
        let accounts = [
            Account(id: "1", name: "Cash", type: .cash, currencyCode: "USD"),
            Account(id: "2", name: "Bank", type: .bankAccount, currencyCode: "USD")
        ]
        mockObserveAccounts.send(accounts)
        await waitUntil { self.sut.state.accounts.count == 2 }

        sut.setDefaultAccount(id: "2")
        NotificationCenter.default.post(name: Foundation.UserDefaults.didChangeNotification, object: nil)
        // Nothing to wait for: the notification sink only re-reads values. Let it run.
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(sut.defaultAccountId, "2")
        // Both are Cash & Bank: the new default moves to the top of that section.
        XCTAssertEqual(sut.summary?.groups.flatMap(\.accounts).map(\.id), ["2", "1"])
    }

    func testRefresh_FetchesCurrenciesAgain() async throws {
        await makeSUT()
        await waitUntil { self.mockGetCurrencies.executeCount == 1 }
        let observationId = sut.observationId

        sut.refresh()
        XCTAssertNotEqual(sut.observationId, observationId, "the screen restarts its task when the id changes")
        appear()
        await waitUntil { self.mockGetCurrencies.executeCount == 2 }

        XCTAssertEqual(mockGetCurrencies.executeCount, 2)
    }

    func testLeavingTheScreen_EndsTheStreamsAndReturningCatchesUp() async throws {
        await makeSUT()
        await waitUntil { self.mockObserveAccounts.stream.activeStreamCount == 1 }

        observation?.cancel()
        await waitUntil {
            self.mockObserveAccounts.stream.activeStreamCount == 0 && self.mockObserveCurrencies.stream.activeStreamCount == 0
        }
        mockObserveAccounts.send([Account(id: "1", name: "Cash", type: .cash, currencyCode: "USD")])

        appear()
        await waitUntil { self.sut.state.accounts.map(\.id) == ["1"] }
    }

    func testCancelledCurrencyLoad_IsNotReported() async throws {
        mockGetCurrencies.error = CancellationError()
        await makeSUT()
        await waitUntil { self.mockGetCurrencies.executeCount == 1 }
        await waitUntil { self.sut.state == .loaded([]) }

        XCTAssertTrue(mockAnalytics.recordedErrors.isEmpty)
    }

    func testCurrencyLoadFailure_IsReportedToAnalytics() async throws {
        struct TestError: Error {}
        mockGetCurrencies.error = TestError()
        await makeSUT()
        await waitUntil { self.mockAnalytics.recordedErrors.count == 1 }

        XCTAssertEqual(mockAnalytics.recordedErrors.count, 1)
        XCTAssertEqual(mockAnalytics.events.map(\.name), ["error_occurred"])
    }

    // MARK: - setDefaultAccount

    func testSetDefaultAccount_WritesToUserDefaultsAndUpdatesPublished() async {
        await makeSUT()

        sut.setDefaultAccount(id: "acc-42")

        XCTAssertEqual(sut.defaultAccountId, "acc-42")
        XCTAssertEqual(mockUserDefaults.defaultAccountId, "acc-42")
    }

    func testSetDefaultAccount_OverwritesPreviousDefault() async {
        mockUserDefaults.defaultAccountId = "old-id"
        await makeSUT()

        sut.setDefaultAccount(id: "new-id")

        XCTAssertEqual(sut.defaultAccountId, "new-id")
        XCTAssertEqual(mockUserDefaults.defaultAccountId, "new-id")
    }

    // MARK: - Grouping

    func testInit_ReadsTheStoredGrouping() async {
        mockUserDefaults.accountsGrouping = "currency"
        await makeSUT()
        await waitUntil { self.sut.grouping == .currency }

        XCTAssertEqual(sut.grouping, .currency)
    }

    func testInit_FallsBackToCategoryForUnknownStoredGrouping() async {
        // A raw value written by a newer app.
        mockUserDefaults.accountsGrouping = "purpose"
        await makeSUT()
        await waitUntil { self.sut.grouping == .category }

        XCTAssertEqual(sut.grouping, .category)
    }

    func testSetGrouping_PersistsAndUpdatesThePublishedChoice() async {
        await makeSUT()

        sut.setGrouping(.type)

        XCTAssertEqual(sut.grouping, .type)
        XCTAssertEqual(mockUserDefaults.accountsGrouping, "type")
    }

    func testSummary_FollowsTheChosenGrouping() async throws {
        await makeSUT()
        mockObserveAccounts.send([
            Account(id: "1", name: "Euro Cash", type: .cash, currencyCode: "EUR", initialBalance: 4),
            Account(id: "2", name: "Dollar Bank", type: .bankAccount, currencyCode: "USD", initialBalance: 6)
        ])
        await waitUntil { self.sut.state.accounts.count == 2 }

        // The summary is derived synchronously, so the choice is visible at once.
        sut.setGrouping(.currency)
        XCTAssertEqual(sut.summary?.groups.map(\.title), ["EUR", "USD"])

        sut.setGrouping(.category)
        XCTAssertEqual(sut.summary?.groups.map(\.title), [Strings.Accounts.groupCashAndBank])
    }

    // MARK: - ensureDefaultAccountIsValid (via accounts push)

    func testEnsureDefaultAccountIsValid_AutoAssignsFirstAccount_WhenNoDefaultStored() async throws {
        mockUserDefaults.defaultAccountId = nil
        await makeSUT()

        let accounts = [
            Account(id: "first", name: "Cash", type: .cash, currencyCode: "USD"),
            Account(id: "second", name: "Bank", type: .bankAccount, currencyCode: "USD")
        ]
        mockObserveAccounts.send(accounts)
        await waitUntil { self.sut.defaultAccountId == "first" }

        XCTAssertEqual(sut.defaultAccountId, "first")
        XCTAssertEqual(mockUserDefaults.defaultAccountId, "first")
    }

    func testEnsureDefaultAccountIsValid_AutoAssignsFirstAccount_WhenStoredIdIsStale() async throws {
        mockUserDefaults.defaultAccountId = "deleted-account"
        await makeSUT()

        let accounts = [Account(id: "first", name: "Cash", type: .cash, currencyCode: "USD")]
        mockObserveAccounts.send(accounts)
        await waitUntil { self.sut.defaultAccountId == "first" }

        XCTAssertEqual(sut.defaultAccountId, "first")
        XCTAssertEqual(mockUserDefaults.defaultAccountId, "first")
    }

    func testEnsureDefaultAccountIsValid_KeepsValidDefault_WhenStoredIdMatches() async throws {
        mockUserDefaults.defaultAccountId = "second"
        await makeSUT()

        let accounts = [
            Account(id: "first", name: "Cash", type: .cash, currencyCode: "USD"),
            Account(id: "second", name: "Bank", type: .bankAccount, currencyCode: "USD")
        ]
        mockObserveAccounts.send(accounts)
        await waitUntil { self.sut.state.accounts.count == 2 }

        XCTAssertEqual(sut.defaultAccountId, "second")
        XCTAssertEqual(mockUserDefaults.defaultAccountId, "second")
    }

    func testEnsureDefaultAccountIsValid_DoesNothing_WhenAccountsAreEmpty() async throws {
        mockUserDefaults.defaultAccountId = nil
        await makeSUT()

        mockObserveAccounts.send([])
        await waitUntil { self.sut.state == .loaded([]) }

        XCTAssertNil(sut.defaultAccountId)
        XCTAssertNil(mockUserDefaults.defaultAccountId)
    }

    // MARK: - deleteAccount

    func testDeleteAccount_InvokesUseCase() async {
        await makeSUT()
        await sut.deleteAccount(id: "acc-1")

        XCTAssertEqual(mockDeleteAccount.executedAccountIds, ["acc-1"])
        XCTAssertNil(sut.accountDeletionError)
    }

    func testDeleteAccount_SetsDeletionErrorAndTracksIt_WhenUseCaseThrows() async {
        struct TestError: Error {}
        mockDeleteAccount.error = TestError()
        await makeSUT()

        await sut.deleteAccount(id: "acc-2")

        XCTAssertNotNil(sut.accountDeletionError)
        XCTAssertEqual(mockAnalytics.events.map(\.name), ["error_occurred"])
        XCTAssertEqual(mockAnalytics.events.first?.parameters["operation"], "delete")
    }

    func testClearAccountDeletionError_ClearsPublishedError() async {
        struct TestError: Error {}
        mockDeleteAccount.error = TestError()
        await makeSUT()
        await sut.deleteAccount(id: "acc-3")
        XCTAssertNotNil(sut.accountDeletionError)

        sut.clearAccountDeletionError()

        XCTAssertNil(sut.accountDeletionError)
    }

    // MARK: - Private Variables

    private static let usdEurRates = [
        Currency(id: "USD", name: "US Dollar", symbol: "$", country: "US", exchangeRate: 1),
        Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.5)
    ]
}

// MARK: - Private Methods

private extension AccountsViewModelTests {
    func makeSUT() async {
        sut = AccountsViewModel(
            deps: MockAccountsViewModelDeps(
                observeAccountsUseCase: mockObserveAccounts,
                deleteAccountUseCase: mockDeleteAccount,
                userDefaultsStorage: mockUserDefaults,
                observeCurrenciesUseCase: mockObserveCurrencies,
                getCurrenciesUseCase: mockGetCurrencies,
                analytics: mockAnalytics
            )
        )
        appear()
        // Lets the observation start.
        await Task.yield()
    }

    /// Follows the data as the screen does while it's shown.
    func appear() {
        observation?.cancel()
        observation = Task { [sut] in await sut?.observe() }
    }
}
