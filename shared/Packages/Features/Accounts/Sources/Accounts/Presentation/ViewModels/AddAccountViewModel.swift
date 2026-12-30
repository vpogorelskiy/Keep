#if canImport(SkipFuse)
import SkipFuse
#endif
import AccountsApi
import Analytics
import Assets
import CoreDomain
import CoreUtilities
import Foundation
import IconPickerApi
import Icons
import Observation

/// What the account form reads and saves.
public protocol AddAccountViewModelDeps {
    var createAccountUseCase: CreateAccountUseCase { get }
    var getAccountUseCase: GetAccountUseCase { get }
    var getAccountsUseCase: GetAccountsUseCase { get }
    var deleteAccountUseCase: DeleteAccountUseCase { get }
    var recordIconUsageUseCase: RecordIconUsageUseCase { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var analytics: any AnalyticsService { get }
}

/// State and actions of the account form, for creating and editing.
@MainActor
@Observable
public final class AddAccountViewModel {
    public typealias Deps = AddAccountViewModelDeps

    // MARK: - Public Variables

    public var name: String = ""
    public var selectedType: AccountType = .cash
    public var currencyCode: String = ""
    public var initialBalance: String = ""
    public var selectedIcon: String = ""
    public var selectedColor: String = ""
    public var isIncludedInTotal: Bool = true
    public var isDefault: Bool = false
    /// True when the toggle must stay on and cannot be turned off.
    ///
    /// Either this account is already the default, or it will become the very first account.
    public private(set) var isDefaultLocked: Bool = false
    public private(set) var state: AccountFormViewState = .editing
    public private(set) var loadedAccount: Account?

    /// Saving or deleting; the form takes no other action until it finishes.
    public var isBusy: Bool {
        state == .saving || state == .deleting
    }

    /// The name the delete confirmation shows: the saved name, not the one being typed.
    public var deletionAccountName: String {
        loadedAccount?.name ?? name
    }

    public var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Form mode for display (create vs edit). When editing, loadedAccount is set after load completes.
    public var formMode: AccountFormMode {
        if let account = loadedAccount {
            return .edit(account)
        }
        return .create
    }

    // MARK: - Constructors

    /// - Parameter accountId: the account to edit; `nil` creates one.
    public init(
        deps: Deps,
        accountId: String? = nil
    ) {
        self.deps = deps
        self.userDefaultsStorage = deps.userDefaultsStorage
        self.accountId = accountId
        if accountId == nil {
            resetForm()
        } else {
            state = .loadingAccount
        }
    }

    // MARK: - Public Methods

    /// Loads the account being edited, or checks whether the new one is the first. Runs once.
    ///
    /// The screen calls it from `.task`, which runs again after a pushed picker closes. The load has its own
    /// task: a cancelled or repeated one would lose or overwrite what the user entered.
    public func start() {
        guard loadTask == nil else { return }
        loadTask = Task {
            if let accountId {
                await loadStoredAccount(id: accountId)
            } else {
                await checkIfFirstAccount()
            }
        }
    }

    public func loadAccount(_ account: Account) {
        editingAccountId = account.id
        name = account.name
        selectedType = account.type
        currencyCode = account.currencyCode
        initialBalance = account.initialBalance.plainString(fractionDigits: Amount.fractionDigits(currencyCode: account.currencyCode))
        selectedIcon = account.icon ?? account.type.iconId
        isIconCustom = account.icon.map { $0 != account.type.iconId } ?? false
        selectedColor = account.color ?? Colors.Accounts.default
        isIncludedInTotal = account.isIncludedInTotal
        isDefault = userDefaultsStorage.defaultAccountId == account.id
        isDefaultLocked = isDefault
    }

    public func save() {
        guard !isBusy, validate() else { return }

        state = .saving

        Task {
            do {
                let balance = parsedInitialBalance ?? .zero
                let accountId = editingAccountId ?? UUID().uuidString
                let account = Account(
                    id: accountId,
                    name: name.normalizedEntityName,
                    type: selectedType,
                    currencyCode: currencyCode,
                    initialBalance: balance,
                    transactionsBalance: loadedAccount?.transactionsBalance ?? 0,
                    isIncludedInTotal: isIncludedInTotal,
                    icon: selectedIcon,
                    color: selectedColor,
                    createdAt: Date(),
                    updatedAt: Date()
                )

                try await deps.createAccountUseCase.execute(account: account)

                if isDefault {
                    userDefaultsStorage.defaultAccountId = accountId
                } else if userDefaultsStorage.defaultAccountId == accountId {
                    userDefaultsStorage.defaultAccountId = nil
                }

                deps.recordIconUsageUseCase.execute(iconId: selectedIcon)
                state = .saved
                Logger.shared.info("Account saved: \(account.name)")
            } catch {
                state = .error(error.localizedDescription)
                Logger.shared.error("Failed to save account: \(error)")
                deps.analytics.trackError(layer: .presentation, error: error, entityType: .account, operation: .save)
            }
        }
    }

    /// Deletes the account being edited (with its transactions); `state` becomes `.deleted`.
    public func deleteAccount() {
        guard !isBusy, let accountId = editingAccountId else { return }
        state = .deleting
        Task {
            do {
                try await deps.deleteAccountUseCase.execute(accountId: accountId)
                state = .deleted
                Logger.shared.info("Account deleted: \(accountId)")
            } catch {
                state = .error(error.localizedDescription)
                Logger.shared.error("Failed to delete account \(accountId): \(error)")
                deps.analytics.trackError(layer: .presentation, error: error, entityType: .account, operation: .delete)
            }
        }
    }

    /// Closes a save, delete or load error and returns to the form with what it held.
    public func dismissError() {
        if case .error = state {
            state = .editing
        }
    }

    public func resetForm() {
        loadedAccount = nil
        editingAccountId = nil
        name = ""
        selectedType = .default
        currencyCode = userDefaultsStorage.defaultCurrencyId
        initialBalance = "0"
        selectedIcon = AccountType.default.iconId
        isIconCustom = false
        selectedColor = Colors.Accounts.default
        isIncludedInTotal = true
        isDefault = false
        isDefaultLocked = false
        state = .editing
    }

    // MARK: - Private Variables

    private let deps: Deps
    /// Stored, because its setters need a mutable value and `deps` is read-only.
    @ObservationIgnored private var userDefaultsStorage: UserDefaultsStorageProtocol
    private let accountId: String?
    /// The one-time load; set when it starts.
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var editingAccountId: String?
    /// Whether the user picked the icon; until then it follows the account type.
    @ObservationIgnored private var isIconCustom = false
}

// MARK: - Private Methods

private extension AddAccountViewModel {
    func loadStoredAccount(id: String) async {
        do {
            if let account = try await deps.getAccountUseCase.execute(id: id) {
                loadAccount(account)
                loadedAccount = account
                state = .editing
            } else {
                state = .error(Strings.Accounts.errorAccountNotFound)
                Logger.shared.error("Account not found: \(id)")
            }
        } catch {
            state = .error(error.localizedDescription)
            Logger.shared.error("Failed to load account: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .account, operation: .read)
        }
    }

    /// Locks the 'Make Default' toggle on when there are no existing accounts yet,
    /// so the very first account is always saved as the default.
    func checkIfFirstAccount() async {
        do {
            let existing = try await deps.getAccountsUseCase.execute()
            if existing.isEmpty {
                isDefault = true
                isDefaultLocked = true
            }
        } catch {
            Logger.shared.error("Failed to check existing accounts: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .account, operation: .read)
        }
    }

    /// The typed balance, rounded to the account currency; the decimal pad may produce a comma separator.
    ///
    /// Nil when it isn't a number or exceeds `Amount.maxInputMagnitude`.
    private var parsedInitialBalance: Amount? {
        Amount(
            string: initialBalance.replacingOccurrences(of: ",", with: "."),
            fractionDigits: Amount.fractionDigits(currencyCode: currencyCode)
        )
    }

    func validate() -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedName.isEmpty {
            state = .error(Strings.Accounts.errorAccountNameCannotBeEmpty)
            return false
        }

        guard parsedInitialBalance != nil else {
            state = .error(Strings.Accounts.errorInvalidBalanceAmount)
            return false
        }

        return true
    }
}

// MARK: - AccountFormContext
extension AddAccountViewModel: AccountFormContext {
    public func setAccountType(_ type: AccountType) {
        selectedType = type
        if !isIconCustom {
            selectedIcon = type.iconId
        }
    }

    public func setCurrencyCode(_ code: String) {
        currencyCode = code
    }

    public func setSelectedIcon(_ id: String) {
        selectedIcon = id
        isIconCustom = id != selectedType.iconId
    }

    public var selectedAccountType: AccountType {
        selectedType
    }

    public var selectedIconId: String {
        selectedIcon
    }

    /// The type's icon stands in for a parent, so its section is boosted.
    public func iconPickerRequest(recentIconIds: [String]) -> IconPickerRequest {
        IconPickerRequest(
            currentIconId: selectedIcon,
            name: name,
            subtitle: selectedType.displayName,
            suggestionFallbackName: selectedType.displayName,
            suggestionContext: IconSuggestionContext(parentIconId: selectedType.iconId),
            recentIconIds: recentIconIds,
            sectionOrder: .account
        )
    }
}
