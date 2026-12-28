#if canImport(SkipFuse)
import SkipFuse
#endif
import AccountsApi
import Analytics
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation
import Observation

/// Home's Balance card: net worth, assets and liabilities from `AccountsSummary` (ADR 0024),
/// kept current with the accounts, the exchange rates and the default currency.
@MainActor
@Observable
public final class AccountsBalanceCardViewModel {
    public typealias Deps = AccountsViewModelDeps

    // MARK: - Public Variables

    /// Nil until the accounts and the first exchange-rate load are in.
    ///
    /// Home hides the section until then, so the first net worth never converts other currencies 1:1 because
    /// rates weren't loaded yet.
    private(set) var state: HomeBalanceCardState?

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Follows the accounts, the rates and the default currency until the calling task is cancelled. The
    /// section calls it from `.task`: when Home reappears it starts from the current values and refreshes
    /// the rates.
    func observe() async {
        // Registered before the first read, so a change in between isn't missed.
        let defaultsChanges = NotificationCenter.default.events(named: UserDefaults.didChangeNotification)
        defaultCurrencyMayHaveChanged()
        async let currency: Void = observeDefaultCurrency(defaultsChanges)
        async let currencies: Void = observeCurrencies()
        async let accounts: Void = observeAccounts()
        await loadCurrencies()
        _ = await (currency, currencies, accounts)
    }

    // MARK: - Private Variables

    private let deps: Deps
    /// Nil until the first accounts arrive.
    @ObservationIgnored private var accounts: [Account]?
    /// Units of each currency per 1 unit of the default currency.
    @ObservationIgnored private var ratesByCode: [String: Double] = [:]
    @ObservationIgnored private var currencyCode = ""
    /// The first `loadCurrencies()` finished (loaded, or failed and logged: then 1:1, `AccountsSummary`).
    @ObservationIgnored private var hasLoadedRates = false
}

// MARK: - Private Methods

private extension AccountsBalanceCardViewModel {
    func rebuild() {
        guard let accounts, hasLoadedRates else { return }
        let summary = AccountsSummary(accounts: accounts, currencyCode: currencyCode, ratesByCode: ratesByCode)
        let newState = HomeBalanceCardState(summary: summary)
        // Only a real change re-renders Home: the streams repeat equal values.
        if newState != state {
            state = newState
        }
    }

    func defaultCurrencyMayHaveChanged() {
        let code = deps.userDefaultsStorage.defaultCurrencyId
        guard code != currencyCode else { return }
        currencyCode = code
        rebuild()
    }

    func observeDefaultCurrency(_ defaultsChanges: AsyncStream<Void>) async {
        for await _ in defaultsChanges {
            defaultCurrencyMayHaveChanged()
        }
    }

    func observeAccounts() async {
        for await accounts in deps.observeAccountsUseCase.execute() {
            self.accounts = accounts
            rebuild()
        }
    }

    func observeCurrencies() async {
        for await currencies in deps.observeCurrenciesUseCase.execute() {
            applyRates(of: currencies)
            rebuild()
        }
    }

    /// Loads the currencies (with the device's custom rates) and applies their rates; the store then keeps
    /// sending changes to `observeCurrencies()`. A failure keeps the rates already known.
    func loadCurrencies() async {
        do {
            applyRates(of: try await deps.getCurrenciesUseCase.execute())
        } catch is CancellationError {
            Logger.shared.info("Home Balance: currencies load cancelled")
            return
        } catch {
            Logger.shared.error("Home Balance: failed to load currencies for net worth: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, operation: .read)
        }
        hasLoadedRates = true
        rebuild()
    }

    func applyRates(of currencies: [Currency]) {
        ratesByCode = Dictionary(currencies.map { ($0.id, $0.exchangeRate) }) { first, _ in first }
    }
}
