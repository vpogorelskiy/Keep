import AccountsApi
import Combine
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation
@testable import Currencies

final class MockRefreshCurrencyRatesUseCase: RefreshCurrencyRatesUseCase, @unchecked Sendable {
    var callCount = 0
    var error: Error?

    func execute() async throws {
        callCount += 1
        if let error { throw error }
    }
}

final class MockSetDefaultCurrencyUseCase: SetDefaultCurrencyUseCase, @unchecked Sendable {
    var receivedIds: [String] = []
    var onExecute: ((String) -> Void)?

    func execute(currencyId: String) async {
        receivedIds.append(currencyId)
        onExecute?(currencyId)
    }
}

final class MockGetAccountsUseCase: GetAccountsUseCase {
    var accounts: [Account] = []
    var error: Error?

    func execute() async throws -> [Account] {
        if let error { throw error }
        return accounts
    }
}

final class MockObserveAccountsUseCase: ObserveAccountsUseCase {
    let subject = PassthroughSubject<[Account], Never>()
    private(set) var executeCount = 0

    func execute() -> AnyPublisher<[Account], Never> {
        executeCount += 1
        return subject.eraseToAnyPublisher()
    }
}

extension Account {
    static func test(
        id: String,
        name: String = "Account",
        currencyCode: String,
        balance: Amount = .zero
    ) -> Account {
        Account(id: id, name: name, type: .cash, currencyCode: currencyCode, initialBalance: balance)
    }
}

/// Domain Deps backed by mocks and a real `CurrencyPreferencesStore` over in-memory defaults.
final class TestCurrenciesDeps:
    GetCurrenciesUseCaseImplDeps,
    ObserveCurrenciesUseCaseImplDeps,
    SetDefaultCurrencyUseCaseImplDeps,
    SetupDefaultCurrencyIfNeededUseCaseImplDeps,
    @unchecked Sendable {
    let store: MockCurrenciesStore
    let defaults: MockUserDefaultsStorage
    let preferences: CurrencyPreferencesStore
    let refresh = MockRefreshCurrencyRatesUseCase()

    var currenciesStore: CurrenciesStoreProtocol { store }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { preferences }
    var userDefaultsStorage: UserDefaultsStorageProtocol { defaults }
    var refreshCurrencyRatesUseCase: RefreshCurrencyRatesUseCase { refresh }
    var getCurrenciesUseCase: GetCurrenciesUseCase { GetCurrenciesUseCaseImpl(deps: self) }

    init(
        currencies: [Currency] = [],
        defaultCurrencyId: String? = "USD"
    ) {
        store = MockCurrenciesStore(initialCurrencies: currencies)
        defaults = MockUserDefaultsStorage()
        if let defaultCurrencyId {
            defaults.set(defaultCurrencyId, forKey: UserDefaultsKey.defaultCurrencyId.rawValue)
        }
        preferences = CurrencyPreferencesStore(userDefaults: defaults)
    }
}

/// View model Deps on top of `TestCurrenciesDeps`.
@MainActor
struct TestCurrenciesViewModelDeps: CurrenciesViewModelDeps, CurrencyDetailsViewModelDeps {
    let domain: TestCurrenciesDeps
    let setDefault = MockSetDefaultCurrencyUseCase()
    let getAccounts = MockGetAccountsUseCase()

    var getCurrenciesUseCase: GetCurrenciesUseCase { domain.getCurrenciesUseCase }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { ObserveCurrenciesUseCaseImpl(deps: domain) }
    var currenciesStore: CurrenciesStoreProtocol { domain.store }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { domain.preferences }
    var userDefaultsStorage: UserDefaultsStorageProtocol { domain.defaults }
    var setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase { setDefault }
    var getAccountsUseCase: GetAccountsUseCase { getAccounts }
}

enum TestCurrencies {
    static let usd = Currency(id: "USD", name: "United States dollar", symbol: "$", country: "United States", exchangeRate: 1)
    static let eur = Currency(id: "EUR", name: "Euro", symbol: "€", country: "Eurozone", exchangeRate: 0.8)
    static let rsd = Currency(id: "RSD", name: "Serbian dinar", symbol: "DIN", country: "Serbia", exchangeRate: 100)
    static let chf = Currency(id: "CHF", name: "Swiss franc", symbol: "Fr", country: "Switzerland", exchangeRate: 0.9)
    static let dzd = Currency(id: "DZD", name: "Algerian dinar", symbol: "DA", country: "Algeria", exchangeRate: 130)
    static let all = [usd, eur, rsd, chf, dzd]
}
