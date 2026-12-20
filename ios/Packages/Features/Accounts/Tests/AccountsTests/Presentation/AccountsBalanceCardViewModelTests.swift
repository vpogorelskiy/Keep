import AccountsApi
import Combine
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import FactoryKit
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

    override func setUp() {
        super.setUp()
        mockObserveAccounts = MockObserveAccountsUseCase()
        mockUserDefaults = MockUserDefaultsStorage()
        mockUserDefaults.defaultCurrencyId = "USD"
        mockObserveCurrencies = MockObserveCurrenciesUseCase()
        mockGetCurrencies = MockGetCurrenciesUseCase()
        mockAnalytics = MockAnalyticsService()
        let observeAccounts = mockObserveAccounts!
        let userDefaults = mockUserDefaults!
        Container.shared.observeAccountsUseCase.register { observeAccounts }
        Container.shared.userDefaultsStorage.register { userDefaults }
    }

    override func tearDown() {
        Container.shared.reset()
        mockObserveAccounts = nil
        mockUserDefaults = nil
        mockObserveCurrencies = nil
        mockGetCurrencies = nil
        mockAnalytics = nil
        super.tearDown()
    }

    // MARK: - Tests

    func testStateIsNilUntilStarted() {
        let sut = makeSUT()
        mockObserveAccounts.send(Self.accounts)
        XCTAssertNil(sut.state, "Home hides the section until the accounts load")
    }

    func testShowsNetWorthAssetsAndLiabilities() async {
        let sut = makeSUT()
        sut.start()
        mockObserveAccounts.send(Self.accounts)
        let expected = state(Self.accounts, currencyCode: "USD", rates: [:])
        await waitUntil { sut.state == expected }
        XCTAssertEqual(sut.state?.netWorthKind, .balance(isNegative: false))
        XCTAssertEqual(sut.state?.liabilitiesKind, .balance(isNegative: true))
    }

    func testNegativeNetWorthUsesTheNegativeKind() async {
        let sut = makeSUT()
        sut.start()
        mockObserveAccounts.send([Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD", initialBalance: -200)])
        await waitUntil { sut.state?.netWorthKind == .balance(isNegative: true) }
    }

    func testRatesConvertOtherCurrencies() async {
        // The one-off load and the observer read the same store in the app; keep the mocks consistent.
        mockGetCurrencies.currencies = Self.usdEurRates
        let sut = makeSUT()
        sut.start()
        let accounts = [Account(id: "eur", name: "Euro", type: .bankAccount, currencyCode: "EUR", initialBalance: 50)]
        mockObserveAccounts.send(accounts)
        mockObserveCurrencies.send(Self.usdEurRates)
        let expected = state(accounts, currencyCode: "USD", rates: ["USD": 1, "EUR": 0.5])
        await waitUntil { sut.state == expected }
    }

    func testFirstStateAlreadyUsesTheLoadedRates() async {
        mockGetCurrencies.currencies = Self.usdEurRates
        let sut = makeSUT()
        var published: [HomeBalanceCardState] = []
        let recording = sut.$state.compactMap { $0 }.sink { published.append($0) }
        defer { recording.cancel() }
        let accounts = [Account(id: "eur", name: "Euro", type: .bankAccount, currencyCode: "EUR", initialBalance: 50)]

        sut.start()
        mockObserveAccounts.send(accounts)

        let converted = state(accounts, currencyCode: "USD", rates: ["USD": 1, "EUR": 0.5])
        await waitUntil { sut.state == converted }
        XCTAssertEqual(published.first, converted, "the card never shows EUR converted 1:1 before the rates load")
    }

    func testDefaultCurrencyChangeRebuilds() async {
        // The one-off load and the observer read the same store in the app; keep the mocks consistent.
        mockGetCurrencies.currencies = Self.usdEurRates
        let sut = makeSUT()
        sut.start()
        let accounts = [Account(id: "usd", name: "Dollars", type: .bankAccount, currencyCode: "USD", initialBalance: 100)]
        mockObserveCurrencies.send(Self.usdEurRates)
        mockObserveAccounts.send(accounts)
        await waitUntil { sut.state == self.state(accounts, currencyCode: "USD", rates: ["USD": 1, "EUR": 0.5]) }

        mockUserDefaults.defaultCurrencyId = "EUR"
        NotificationCenter.default.post(name: UserDefaults.didChangeNotification, object: nil)

        let expected = state(accounts, currencyCode: "EUR", rates: ["USD": 1, "EUR": 0.5])
        await waitUntil { sut.state == expected }
    }

    func testCurrenciesLoadFailureIsTrackedAndKeepsTheCard() async {
        mockGetCurrencies.error = NSError(domain: "test", code: 1)
        let sut = makeSUT()
        sut.start()
        mockObserveAccounts.send(Self.accounts)
        await waitUntil { self.mockAnalytics.recordedErrors.count == 1 }
        await waitUntil { sut.state != nil }
    }

    func testStartingAgainRefreshesTheRates() async {
        let sut = makeSUT()
        sut.start()
        await waitUntil { self.mockGetCurrencies.executeCount == 1 }

        sut.start() // Home reappears.

        await waitUntil { self.mockGetCurrencies.executeCount == 2 }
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

    func makeSUT() -> AccountsBalanceCardViewModel {
        AccountsBalanceCardViewModel(
            deps: MockAccountsViewModelDeps(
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
