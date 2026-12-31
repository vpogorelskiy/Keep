import AccountsApi
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import Foundation
import TestSupport
import XCTest
@testable import Accounts

/// Home's Balance card: hidden until started, net worth with assets and liabilities in
/// the default currency, kept current with accounts, rates and the default currency.
@MainActor
final class AccountsBalanceCardViewModelTests: XCTestCase {
    // MARK: - Public Variables

    var mockObserveAccounts: MockObserveAccountsUseCase!
    var mockUserDefaults: MockUserDefaultsStorage!
    var mockObserveCurrencies: MockObserveCurrenciesUseCase!
    var mockGetCurrencies: MockGetCurrenciesUseCase!
    var mockAnalytics: MockAnalyticsService!
    /// Stands in for the section's `.task`.
    var observation: Task<Void, Never>?

    override func setUp() async throws {
        try await super.setUp()
        mockObserveAccounts = MockObserveAccountsUseCase()
        mockUserDefaults = MockUserDefaultsStorage()
        mockUserDefaults.defaultCurrencyId = "USD"
        mockObserveCurrencies = MockObserveCurrenciesUseCase()
        mockGetCurrencies = MockGetCurrenciesUseCase()
        mockAnalytics = MockAnalyticsService()
    }

    override func tearDown() async throws {
        observation?.cancel()
        observation = nil
        mockObserveAccounts = nil
        mockUserDefaults = nil
        mockObserveCurrencies = nil
        mockGetCurrencies = nil
        mockAnalytics = nil
        try await super.tearDown()
    }

    // MARK: - Tests

    func testStateIsNilUntilStarted() {
        let sut = makeSUT()
        mockObserveAccounts.send(Self.accounts)
        XCTAssertNil(sut.state, "Home hides the section until the accounts load")
    }

    func testShowsNetWorthAssetsAndLiabilities() async {
        let sut = makeSUT()
        appear(sut)
        mockObserveAccounts.send(Self.accounts)
        let expected = state(Self.accounts, currencyCode: "USD", rates: [:])
        await waitUntil { sut.state == expected }
        XCTAssertEqual(sut.state?.netWorthKind, .balance(isNegative: false))
        XCTAssertEqual(sut.state?.liabilitiesKind, .balance(isNegative: true))
    }

    func testNegativeNetWorthUsesTheNegativeKind() async {
        let sut = makeSUT()
        appear(sut)
        mockObserveAccounts.send([Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD", initialBalance: -200)])
        await waitUntil { sut.state?.netWorthKind == .balance(isNegative: true) }
    }

    func testRatesConvertOtherCurrencies() async {
        // The one-off load and the observer read the same store in the app; keep the mocks consistent.
        mockGetCurrencies.currencies = Self.usdEurRates
        let sut = makeSUT()
        appear(sut)
        let accounts = [Account(id: "eur", name: "Euro", type: .bankAccount, currencyCode: "EUR", initialBalance: 50)]
        mockObserveAccounts.send(accounts)
        mockObserveCurrencies.send(Self.usdEurRates)
        let expected = state(accounts, currencyCode: "USD", rates: ["USD": 1, "EUR": 0.5])
        await waitUntil { sut.state == expected }
    }

    func testFirstStateAlreadyUsesTheLoadedRates() async {
        let (gate, openGate) = AsyncStream.makeStream(of: Void.self)
        mockGetCurrencies.currencies = Self.usdEurRates
        mockGetCurrencies.gate = gate
        let sut = makeSUT()
        let accounts = [Account(id: "eur", name: "Euro", type: .bankAccount, currencyCode: "EUR", initialBalance: 50)]
        mockObserveAccounts.send(accounts)

        appear(sut)
        await waitUntil { self.mockGetCurrencies.executeCount == 1 && self.mockObserveAccounts.stream.activeStreamCount == 1 }
        // Nothing to wait for: give the accounts time to arrive before the rates.
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertNil(sut.state, "the card never shows EUR converted 1:1 before the rates load")

        openGate.yield()
        let converted = state(accounts, currencyCode: "USD", rates: ["USD": 1, "EUR": 0.5])
        await waitUntil { sut.state == converted }
    }

    func testDefaultCurrencyChangeRebuilds() async {
        // The one-off load and the observer read the same store in the app; keep the mocks consistent.
        mockGetCurrencies.currencies = Self.usdEurRates
        let sut = makeSUT()
        appear(sut)
        let accounts = [Account(id: "usd", name: "Dollars", type: .bankAccount, currencyCode: "USD", initialBalance: 100)]
        mockObserveCurrencies.send(Self.usdEurRates)
        mockObserveAccounts.send(accounts)
        await waitUntil { sut.state == self.state(accounts, currencyCode: "USD", rates: ["USD": 1, "EUR": 0.5]) }

        mockUserDefaults.defaultCurrencyId = "EUR"
        NotificationCenter.default.post(name: Foundation.UserDefaults.didChangeNotification, object: nil)

        let expected = state(accounts, currencyCode: "EUR", rates: ["USD": 1, "EUR": 0.5])
        await waitUntil { sut.state == expected }
    }

    func testCurrenciesLoadFailureIsTrackedAndKeepsTheCard() async {
        mockGetCurrencies.error = NSError(domain: "test", code: 1)
        let sut = makeSUT()
        appear(sut)
        mockObserveAccounts.send(Self.accounts)
        await waitUntil { self.mockAnalytics.recordedErrors.count == 1 }
        await waitUntil { sut.state != nil }
    }

    func testCancelledCurrenciesLoadTracksNothingAndTheNextOneShowsTheCard() async {
        mockGetCurrencies.error = CancellationError()
        let sut = makeSUT()
        appear(sut)
        mockObserveAccounts.send(Self.accounts)
        await waitUntil { self.mockGetCurrencies.executeCount == 1 }
        XCTAssertNil(sut.state, "The rates aren't in, so the card stays hidden")

        mockGetCurrencies.error = nil
        appear(sut) // Home reappears.

        await waitUntil { sut.state != nil }
        XCTAssertTrue(mockAnalytics.events.isEmpty)
    }

    func testStartingAgainRefreshesTheRates() async {
        let sut = makeSUT()
        appear(sut)
        await waitUntil { self.mockGetCurrencies.executeCount == 1 }

        appear(sut) // Home reappears.

        await waitUntil { self.mockGetCurrencies.executeCount == 2 }
    }

    func testLeavingTheScreenEndsTheStreamsAndReturningCatchesUp() async {
        let sut = makeSUT()
        appear(sut)
        await waitUntil { self.mockObserveAccounts.stream.activeStreamCount == 1 }

        observation?.cancel()
        await waitUntil {
            self.mockObserveAccounts.stream.activeStreamCount == 0 && self.mockObserveCurrencies.stream.activeStreamCount == 0
        }
        mockObserveAccounts.send(Self.accounts)
        mockUserDefaults.defaultCurrencyId = "EUR"

        appear(sut)
        let expected = state(Self.accounts, currencyCode: "EUR", rates: [:])
        await waitUntil { sut.state == expected }
    }
}

// MARK: - Private Methods

private extension AccountsBalanceCardViewModelTests {
    static let accounts = [
        Account(id: "bank", name: "Bank", type: .bankAccount, currencyCode: "USD", initialBalance: 1000),
        Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD", initialBalance: -250)
    ]

    static let usdEurRates = [
        Currency(id: "USD", name: "US Dollar", symbol: "$", country: "US", exchangeRate: 1),
        Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.5)
    ]

    /// Follows the data as the section does while it's on screen.
    func appear(_ sut: AccountsBalanceCardViewModel) {
        observation?.cancel()
        observation = Task { await sut.observe() }
    }

    func makeSUT() -> AccountsBalanceCardViewModel {
        AccountsBalanceCardViewModel(
            deps: MockAccountsViewModelDeps(
                observeAccountsUseCase: mockObserveAccounts,
                deleteAccountUseCase: MockDeleteAccountUseCase(),
                userDefaultsStorage: mockUserDefaults,
                observeCurrenciesUseCase: mockObserveCurrencies,
                getCurrenciesUseCase: mockGetCurrencies,
                analytics: mockAnalytics
            )
        )
    }

    func state(
        _ accounts: [Account],
        currencyCode: String,
        rates: [String: Double]
    ) -> HomeBalanceCardState {
        HomeBalanceCardState(summary: AccountsSummary(accounts: accounts, currencyCode: currencyCode, ratesByCode: rates))
    }
}
