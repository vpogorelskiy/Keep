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

/// What the accounts list and Home's Balance card use.
///
/// The accounts, exchange rates for the net worth, the stored preferences, deleting an account, and analytics
/// for failures.
public protocol AccountsViewModelDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var deleteAccountUseCase: DeleteAccountUseCase { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var analytics: any AnalyticsService { get }
}

/// State and actions of the accounts list.
@MainActor
@Observable
public final class AccountsViewModel {
    public typealias Deps = AccountsViewModelDeps

    // MARK: - Public Variables

    public private(set) var state: AccountsViewState = .idle
    public private(set) var defaultAccountId: String?
    public private(set) var accountDeletionError: String?
    /// How the list groups its sections, remembered across launches. Only the management list's
    /// Group-by menu sets it; the account picker follows it.
    private(set) var grouping: AccountsGrouping = .category

    /// Net worth and the grouped list in the default currency (the default account first in its group).
    ///
    /// Derived from the loaded accounts so the two never disagree. `nil` unless accounts are loaded.
    var summary: AccountsSummary? {
        guard case .loaded(let accounts) = state else { return nil }
        return AccountsSummary(
            accounts: accounts,
            grouping: grouping,
            defaultAccountId: defaultAccountId,
            currencyCode: summaryCurrencyCode,
            ratesByCode: ratesByCode
        )
    }

    /// Changes when the screen should call `observe()` again.
    private(set) var observationId = 0

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
        self.userDefaultsStorage = deps.userDefaultsStorage
    }

    // MARK: - Public Methods

    /// Follows the accounts, the rates and the stored preferences until the calling task is cancelled. The
    /// screen calls it from `.task`; when the list reappears it starts from the current values.
    public func observe() async {
        // Registered before the first read, so a change in between isn't missed.
        let defaultsChanges = NotificationCenter.default.events(named: UserDefaults.didChangeNotification)
        grouping = AccountsGrouping(storedValue: userDefaultsStorage.accountsGrouping)
        readDefaultAccountAndCurrency()
        if case .idle = state { state = .loading }
        async let defaults: Void = observeDefaultAccountAndCurrency(defaultsChanges)
        async let rates: Void = observeCurrencyRates()
        async let accounts: Void = observeAccounts()
        await loadCurrencies()
        _ = await (defaults, rates, accounts)
    }

    /// Reads everything again (Retry): the screen restarts `observe()` when `observationId` changes.
    func refresh() {
        state = .loading
        observationId += 1
    }

    public func setDefaultAccount(id: String) {
        userDefaultsStorage.defaultAccountId = id
        defaultAccountId = id
        Logger.shared.info("Default account set: \(id)")
    }

    /// Chooses how the list groups its sections and persists the choice in UserDefaults.
    ///
    /// The list and the account picker open with it next time.
    func setGrouping(_ grouping: AccountsGrouping) {
        userDefaultsStorage.accountsGrouping = grouping.rawValue
        self.grouping = grouping
        Logger.shared.info("Accounts grouping set to \(grouping.rawValue)")
    }

    public func clearAccountDeletionError() {
        accountDeletionError = nil
    }

    public func deleteAccount(id: String) async {
        accountDeletionError = nil
        do {
            try await deps.deleteAccountUseCase.execute(accountId: id)
        } catch {
            accountDeletionError = error.localizedDescription
            Logger.shared.error("Failed to delete account \(id): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .account, operation: .delete)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    /// Stored, because its setters need a mutable value and `deps` is read-only.
    @ObservationIgnored private var userDefaultsStorage: UserDefaultsStorageProtocol
    /// Units of each currency per 1 unit of the default currency.
    private var ratesByCode: [String: Double] = [:]
    private var summaryCurrencyCode = ""
}

// MARK: - Private Methods

private extension AccountsViewModel {
    func observeAccounts() async {
        for await accounts in deps.observeAccountsUseCase.execute() {
            state = .loaded(accounts)
            ensureDefaultAccountIsValid(accounts: accounts)
            Logger.shared.info("Loaded \(accounts.count) accounts")
        }
    }

    /// Keeps the exchange rates used for the net worth current. The store's list is empty at first, so
    /// rates stay empty until `loadCurrencies()` fills the store.
    func observeCurrencyRates() async {
        for await currencies in deps.observeCurrenciesUseCase.execute() {
            ratesByCode = Dictionary(currencies.map { ($0.id, $0.exchangeRate) }) { first, _ in first }
        }
    }

    /// Loads the currencies into the store, which then sends them to `observeCurrencyRates()`.
    func loadCurrencies() async {
        do {
            _ = try await deps.getCurrenciesUseCase.execute()
        } catch is CancellationError {
            Logger.shared.info("Accounts: currencies load cancelled")
        } catch {
            Logger.shared.error("Failed to load currencies for net worth: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, operation: .read)
        }
    }

    /// Ensures a valid default account is always stored in UserDefaults.
    ///
    /// If none is saved or the saved ID no longer matches an existing account,
    /// the first account in the list is assigned and persisted.
    func ensureDefaultAccountIsValid(accounts: [Account]) {
        guard !accounts.isEmpty else { return }

        if let savedId = userDefaultsStorage.defaultAccountId,
           accounts.contains(where: { $0.id == savedId }) {
            return
        }

        let firstId = accounts[0].id
        userDefaultsStorage.defaultAccountId = firstId
        defaultAccountId = firstId
        Logger.shared.info("Default account auto-assigned to first account: \(firstId)")
    }

    /// Re-reads the default account and currency whenever any value in UserDefaults changes.
    ///
    /// Keeps the list in sync after the edit form saves a new default.
    func observeDefaultAccountAndCurrency(_ defaultsChanges: AsyncStream<Void>) async {
        for await _ in defaultsChanges {
            readDefaultAccountAndCurrency()
        }
    }

    /// Writes only real changes: UserDefaults changes often, and each write redraws the list.
    func readDefaultAccountAndCurrency() {
        let accountId = userDefaultsStorage.defaultAccountId
        if defaultAccountId != accountId {
            defaultAccountId = accountId
        }
        let currencyCode = userDefaultsStorage.defaultCurrencyId
        if summaryCurrencyCode != currencyCode {
            summaryCurrencyCode = currencyCode
        }
    }
}
