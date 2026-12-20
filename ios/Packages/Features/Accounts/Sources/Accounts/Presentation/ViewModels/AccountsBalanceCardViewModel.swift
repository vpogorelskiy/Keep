import AccountsApi
import Analytics
import Combine
import CoreDomain
import CoreUtilities
import FactoryKit
import Foundation

/// Home's Balance card: net worth, assets and liabilities from `AccountsSummary` (ADR 0024),
/// kept current with the accounts, the exchange rates and the default currency.
@MainActor
final class AccountsBalanceCardViewModel: ObservableObject {
    typealias Deps = AccountsViewModelDeps

    // MARK: - Public Variables

    /// Nil until the accounts and the first exchange-rate load are in.
    ///
    /// Home hides the section until then, so the first net worth never converts other currencies 1:1 because
    /// rates weren't loaded yet.
    @Published private(set) var state: HomeBalanceCardState?

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Subscribes to the accounts, the rates and the default currency. Safe to call again (the section
    /// calls it from `.task`, which runs again after Home reappears): it then only refreshes the rates.
    func start() {
        guard !isStarted else {
            loadCurrencies()
            return
        }
        isStarted = true
        currencyCode = userDefaultsStorage.defaultCurrencyId
        observeAccountsUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] accounts in
                self?.accounts = accounts
                self?.rebuild()
            }
            .store(in: &cancellables)
        deps.observeCurrenciesUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] currencies in
                self?.ratesByCode = Dictionary(currencies.map { ($0.id, $0.exchangeRate) }) { first, _ in first }
                self?.rebuild()
            }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.defaultCurrencyMayHaveChanged()
            }
            .store(in: &cancellables)
        loadCurrencies()
    }

    // MARK: - Private Variables

    private let deps: Deps
    @Injected(\.observeAccountsUseCase)
    private var observeAccountsUseCase: ObserveAccountsUseCase
    @Injected(\.userDefaultsStorage)
    private var userDefaultsStorage: UserDefaultsStorageProtocol
    /// Nil until the first accounts arrive.
    private var accounts: [Account]?
    /// Units of each currency per 1 unit of the default currency.
    private var ratesByCode: [String: Double] = [:]
    private var currencyCode = ""
    /// The first `loadCurrencies()` finished (loaded, or failed and logged: then 1:1, `AccountsSummary`).
    private var hasLoadedRates = false
    private var isStarted = false
    private var currenciesLoadTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
}

// MARK: - Private Methods

private extension AccountsBalanceCardViewModel {
    func rebuild() {
        guard let accounts, hasLoadedRates else { return }
        let summary = AccountsSummary(accounts: accounts, currencyCode: currencyCode, ratesByCode: ratesByCode)
        let newState = HomeBalanceCardState(summary: summary)
        // Only a real change re-renders Home: the publishers re-emit equal values.
        if newState != state {
            state = newState
        }
    }

    func defaultCurrencyMayHaveChanged() {
        let code = userDefaultsStorage.defaultCurrencyId
        guard code != currencyCode else { return }
        currencyCode = code
        rebuild()
    }

    /// Loads the currencies (with the device's custom rates) and applies their rates; the store then keeps
    /// publishing changes to the subscription in `start()`. A failure keeps the rates already known.
    func loadCurrencies() {
        currenciesLoadTask?.cancel()
        currenciesLoadTask = Task { [weak self, deps] in
            do {
                let currencies = try await deps.getCurrenciesUseCase.execute()
                self?.ratesByCode = Dictionary(currencies.map { ($0.id, $0.exchangeRate) }) { first, _ in first }
            } catch is CancellationError {
                Logger.shared.info("Home Balance: currencies load cancelled")
                return
            } catch {
                Logger.shared.error("Home Balance: failed to load currencies for net worth: \(error)")
                deps.analytics.trackError(layer: .presentation, error: error, operation: .read)
            }
            self?.hasLoadedRates = true
            self?.rebuild()
        }
    }
}
