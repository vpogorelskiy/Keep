import AccountsApi
import Analytics
import Combine
import CoreDomain
import CoreUtilities
import CurrenciesApi
import FactoryKit
import Foundation

/// Services from other modules that `AccountsViewModel` needs: exchange rates for the net worth,
/// and analytics for failures. Integration supplies the conformance; the views factory passes it through.
public protocol AccountsViewModelDeps {
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var analytics: any AnalyticsService { get }
}

/// State and actions of the accounts list.
@MainActor
public final class AccountsViewModel: ObservableObject {
    public typealias Deps = AccountsViewModelDeps

    // MARK: - Public Variables

    @Published public private(set) var state: AccountsViewState = .idle
    @Published public private(set) var defaultAccountId: String?
    @Published public private(set) var accountDeletionError: String?
    /// How the list groups its sections, remembered across launches. Only the management list's
    /// Group-by menu sets it; the account picker follows it.
    @Published private(set) var grouping: AccountsGrouping = .category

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

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
        Task { @MainActor in
            grouping = AccountsGrouping(storedValue: userDefaultsStorage.accountsGrouping)
            defaultAccountId = userDefaultsStorage.defaultAccountId
            summaryCurrencyCode = userDefaultsStorage.defaultCurrencyId
            subscribeToAccounts()
            subscribeToDefaultAccountChanges()
            subscribeToCurrencyRates()
        }
    }

    // MARK: - Public Methods

    public func refresh() {
        state = .loading
        subscribeToAccounts()
        loadCurrencies()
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
            try await deleteAccountUseCase.execute(accountId: id)
        } catch {
            accountDeletionError = error.localizedDescription
            Logger.shared.error("Failed to delete account \(id): \(error)")
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    @Injected(\.observeAccountsUseCase)
    private var observeAccountsUseCase: ObserveAccountsUseCase
    @Injected(\.deleteAccountUseCase)
    private var deleteAccountUseCase: DeleteAccountUseCase
    @Injected(\.userDefaultsStorage)
    private var userDefaultsStorage: UserDefaultsStorageProtocol
    /// Units of each currency per 1 unit of the default currency.
    @Published private var ratesByCode: [String: Double] = [:]
    @Published private var summaryCurrencyCode = ""
    private var observeSubscription: AnyCancellable?
    private var currenciesLoadTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
}

// MARK: - Private Methods

private extension AccountsViewModel {
    func subscribeToAccounts() {
        state = .loading
        observeSubscription?.cancel()
        observeSubscription = observeAccountsUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] accounts in
                guard let self else { return }
                self.state = .loaded(accounts)
                self.ensureDefaultAccountIsValid(accounts: accounts)
                Logger.shared.info("Loaded \(accounts.count) accounts")
            }
    }

    /// Keeps the exchange rates used for the net worth current. The store's publisher starts with an
    /// empty list, so rates stay empty until `loadCurrencies()` fills the store.
    func subscribeToCurrencyRates() {
        deps.observeCurrenciesUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] currencies in
                self?.ratesByCode = Dictionary(currencies.map { ($0.id, $0.exchangeRate) }) { first, _ in first }
            }
            .store(in: &cancellables)
        loadCurrencies()
    }

    /// Loads the currencies into the store, which then publishes them to `subscribeToCurrencyRates`.
    func loadCurrencies() {
        currenciesLoadTask?.cancel()
        currenciesLoadTask = Task { [deps] in
            do {
                _ = try await deps.getCurrenciesUseCase.execute()
            } catch {
                Logger.shared.error("Failed to load currencies for net worth: \(error)")
                deps.analytics.trackError(layer: .presentation, error: error, operation: .read)
            }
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

    /// Re-reads defaultAccountId from UserDefaults whenever any value in UserDefaults changes.
    ///
    /// Keeps the list in sync after the edit form saves a new default and pops back.
    func subscribeToDefaultAccountChanges() {
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                let stored = self.userDefaultsStorage.defaultAccountId
                if self.defaultAccountId != stored {
                    self.defaultAccountId = stored
                }
                // The default currency may have changed too.
                let currencyCode = self.userDefaultsStorage.defaultCurrencyId
                if self.summaryCurrencyCode != currencyCode {
                    self.summaryCurrencyCode = currencyCode
                }
            }
            .store(in: &cancellables)
    }
}
