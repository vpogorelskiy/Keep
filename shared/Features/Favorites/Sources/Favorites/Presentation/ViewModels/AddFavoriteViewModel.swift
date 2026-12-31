#if canImport(SkipFuse)
import SkipFuse
#endif
import AccountsApi
import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import CoreUtilities
import FavoritesApi
import Foundation
import Observation
import TagsApi
import TransactionsApi

/// What the favorite form reads and saves.
public protocol AddFavoriteViewModelDeps {
    var createFavoriteUseCase: CreateFavoriteUseCase { get }
    var updateFavoriteUseCase: UpdateFavoriteUseCase { get }
    var deleteFavoriteUseCase: DeleteFavoriteUseCase { get }
    var getFavoritesUseCase: GetFavoritesUseCase { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var getTransactionsUseCase: GetTransactionsUseCase { get }
    var getRecentTagsUseCase: GetRecentTagsUseCase { get }
    var getTagsUseCase: GetTagsUseCase { get }
    var analytics: any AnalyticsService { get }
}

/// Add / Edit Favorite. Laid out like Add Transaction: type, name, amount card with a keypad
/// (empty = "Any amount"), category or a transfer's destination account, tags.
@MainActor
@Observable
public final class AddFavoriteViewModel {
    public typealias Deps = AddFavoriteViewModelDeps

    /// What the form was opened for.
    public enum Mode: Equatable {
        case create(prefill: AddFavoritePrefill)
        case createFromTransaction(id: String)
        case edit(favoriteId: String)
    }

    // MARK: - Public Variables

    public var type: TransactionType = .expense {
        didSet {
            guard type != oldValue else { return }
            setCategory(categoryId: nil)
        }
    }
    /// Keypad input ("12.5"); empty means "Any amount".
    public private(set) var amount: String = ""
    public var description: String = ""
    public var tags: [String] = []
    public private(set) var error: String?
    /// Whether the form can't be saved yet.
    ///
    /// Stays `true` when loading failed, so a favorite that couldn't be read isn't saved as a new one.
    public private(set) var isLoading = true

    @ObservationIgnored public lazy var categoryRowViewModel: SelectionRowViewModel = {
        SelectionRowViewModel(
            state: .empty(placeholder: Strings.Common.category),
            showClearButton: false
        )
    }()

    @ObservationIgnored public lazy var fromAccountRowViewModel: SelectionRowViewModel = {
        SelectionRowViewModel(
            state: .empty(placeholder: Strings.Favorites.formAccount),
            showClearButton: false
        )
    }()

    @ObservationIgnored public lazy var toAccountRowViewModel: SelectionRowViewModel = {
        SelectionRowViewModel(
            state: .empty(placeholder: Strings.Common.favoriteToAccount),
            showClearButton: false
        )
    }()

    /// The tag row: selected tags, then suggestions (the same row as Add Transaction).
    public var tagChips: [TagChipState] {
        TagChipState.row(selected: tags, recent: recentTags, all: allTags)
    }

    public var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    public var hasAmount: Bool {
        !amount.isEmpty
    }

    /// Currency of the source account ("USD"), or empty while it's unknown.
    public var fromCurrencyCode: String {
        fromAccountId.flatMap { id in accounts.first { $0.id == id }?.currencyCode } ?? ""
    }

    public var isFormValid: Bool {
        guard let fromAccountId else { return false }
        // The amount is optional, but a typed one must parse (and be within `Amount.maxInputMagnitude`).
        guard amount.isEmpty || Amount(string: amount) != nil else { return false }
        if type == .transfer {
            guard let toAccountId, toAccountId != fromAccountId else { return false }
        } else {
            guard categoryId != nil else { return false }
        }
        return true
    }

    // MARK: - Constructors

    public init(
        deps: Deps,
        mode: Mode
    ) {
        self.deps = deps
        self.mode = mode
    }

    // MARK: - Public Methods

    /// Loads the favorite or prefill once, and follows accounts and categories until the calling task is
    /// cancelled.
    ///
    /// The screen calls it from `.task`, which runs again after a pushed picker closes. The load has its own
    /// task: a cancelled or repeated one would lose or overwrite what the user entered.
    public func observe() async {
        if loadTask == nil {
            loadTask = Task { await loadData() }
        }
        async let categories: Void = observeCategories()
        await observeAccounts()
        await categories
    }

    public func setCategory(categoryId: String?) {
        self.categoryId = categoryId
        updateCategoryRowViewModel()
    }

    public func setFromAccountId(accountId: String?) {
        fromAccountId = accountId
        updateAccountRowViewModels()
    }

    public func setToAccountId(accountId: String?) {
        toAccountId = accountId
        updateAccountRowViewModels()
    }

    public func pressKey(_ key: KeypadKey) {
        amount = AmountInputBuffer.applying(key, to: amount)
    }

    /// Back to "Any amount".
    public func clearAmount() {
        amount = ""
    }

    public func toggleTag(_ tag: String) {
        guard let tag = TagName.normalized(tag) else { return }
        if tags.contains(tag) {
            tags.removeAll { $0 == tag }
        } else {
            tags = (tags + [tag]).sorted()
        }
    }

    public func dismissError() {
        error = nil
    }

    public func saveFavorite() async -> Bool {
        guard !isLoading else {
            Logger.shared.info("[AddFavorite] Not saved: the form hasn't loaded")
            return false
        }
        guard isFormValid, let fromAccountId else {
            error = type == .transfer ? Strings.Favorites.errorAccountRequired : Strings.Favorites.errorCategoryRequired
            return false
        }
        error = nil
        let name = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let amountValue = Amount(string: amount)
        let persistedCategoryId = type == .transfer ? nil : categoryId
        let persistedToAccountId = type == .transfer ? toAccountId : nil

        do {
            if let original = editingOriginal {
                var updated = original
                updated.type = type
                updated.amount = amountValue
                updated.accountId = fromAccountId
                updated.toAccountId = persistedToAccountId
                updated.categoryId = persistedCategoryId
                updated.description = name.isEmpty ? nil : name
                updated.tags = TagName.normalized(tags)
                updated.updatedAt = Date()
                try await deps.updateFavoriteUseCase.execute(favorite: updated)
            } else {
                let favorite = Favorite(
                    type: type,
                    amount: amountValue,
                    accountId: fromAccountId,
                    toAccountId: persistedToAccountId,
                    categoryId: persistedCategoryId,
                    description: name.isEmpty ? nil : name,
                    tags: TagName.normalized(tags),
                    order: nextOrder
                )
                try await deps.createFavoriteUseCase.execute(favorite: favorite)
            }
            return true
        } catch {
            Logger.shared.error("[AddFavorite] Failed to save the favorite: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .favorite, operation: .save)
            self.error = error.localizedDescription
            return false
        }
    }

    /// Deletes the favorite being edited. Returns `false` (and sets `error`) on failure.
    public func deleteFavorite() async -> Bool {
        guard case .edit(let favoriteId) = mode else { return false }
        do {
            try await deps.deleteFavoriteUseCase.execute(id: favoriteId)
            return true
        } catch {
            Logger.shared.error("[AddFavorite] Failed to delete favorite \(favoriteId): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .favorite, operation: .delete)
            self.error = error.localizedDescription
            return false
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let mode: Mode

    @ObservationIgnored private var editingOriginal: Favorite?
    private var categoryId: String?
    private var fromAccountId: String?
    private var toAccountId: String?
    @ObservationIgnored private var nextOrder: Int = 0
    private var accounts: [Account] = []
    private var categories: [SpendingCategory] = []
    private var recentTags: [String] = []
    private var allTags: [String] = []

    /// The one-time load; set when it starts.
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var prefetchFinished = false
    @ObservationIgnored private var didReceiveCategoriesSnapshot = false
    @ObservationIgnored private var didReceiveAccountsSnapshot = false
}

// MARK: - FavoriteFormContext

extension AddFavoriteViewModel: FavoriteFormContext {
    public var currentTransactionType: TransactionType { type }

    public var newCategoryShortcutType: CategoryType {
        type.categoryType ?? .expense
    }
}

// MARK: - Private Methods

private extension AddFavoriteViewModel {
    func observeCategories() async {
        for await categories in deps.observeCategoriesUseCase.execute() {
            self.categories = categories
            didReceiveCategoriesSnapshot = true
            updateCategoryRowViewModel()
            finishLoadingIfReady()
        }
    }

    func observeAccounts() async {
        for await accounts in deps.observeAccountsUseCase.execute() {
            self.accounts = accounts
            didReceiveAccountsSnapshot = true
            if fromAccountId == nil {
                fromAccountId = preferredAccountId(in: accounts)
            }
            updateAccountRowViewModels()
            finishLoadingIfReady()
        }
    }

    func finishLoadingIfReady() {
        guard prefetchFinished, didReceiveCategoriesSnapshot, didReceiveAccountsSnapshot else { return }
        isLoading = false
    }

    /// The account a new favorite starts with: the default one, then the last used, then the first.
    func preferredAccountId(in accounts: [Account]) -> String? {
        let candidates = [deps.userDefaultsStorage.defaultAccountId, deps.userDefaultsStorage.lastUsedAccountId]
        let preferred = candidates.compactMap { $0 }.first { id in accounts.contains { $0.id == id } }
        return preferred ?? accounts.first?.id
    }

    func loadTagSuggestions() async {
        recentTags = deps.getRecentTagsUseCase.execute()
        do {
            allTags = try await deps.getTagsUseCase.execute().map(\.name)
        } catch {
            Logger.shared.error("Failed to load tags: \(error.localizedDescription)")
        }
    }

    func loadData() async {
        await loadTagSuggestions()
        do {
            switch mode {
            case .edit(let favoriteId):
                let existingFavorites = try await deps.getFavoritesUseCase.execute()
                guard let favorite = existingFavorites.first(where: { $0.id == favoriteId }) else {
                    Logger.shared.info("[AddFavorite] Favorite \(favoriteId) no longer exists")
                    error = Strings.Favorites.errorFavoriteNotFound
                    return
                }
                editingOriginal = favorite
                apply(FormFields(
                    type: favorite.type,
                    description: favorite.description,
                    amount: favorite.amount,
                    accountId: favorite.accountId,
                    toAccountId: favorite.toAccountId,
                    categoryId: favorite.categoryId
                ))
                tags = favorite.tags.sorted()
            case .create(let prefill):
                apply(FormFields(
                    type: prefill.type,
                    description: prefill.description,
                    amount: prefill.amount,
                    accountId: prefill.accountId,
                    toAccountId: nil,
                    categoryId: prefill.categoryId
                ))
                nextOrder = try await nextFavoriteOrder()
            case .createFromTransaction(let transactionId):
                if let transaction = try await deps.getTransactionsUseCase
                    .execute(predicates: [.transactionId(transactionId)]).first {
                    applyTransaction(transaction)
                } else if let split = CoreDomain.Transaction.mergedSplit(
                    try await deps.getTransactionsUseCase.execute(predicates: [.groupId(transactionId)])
                ) {
                    // A split row of the Transactions list passes the split's `groupId` (ADR 0067).
                    applyTransaction(split)
                } else {
                    Logger.shared.info("[AddFavorite] Transaction \(transactionId) no longer exists; empty form")
                }
                nextOrder = try await nextFavoriteOrder()
            }
            prefetchFinished = true
            finishLoadingIfReady()
        } catch {
            Logger.shared.error("[AddFavorite] Can't load the form: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .favorite, operation: .read)
            self.error = error.localizedDescription
        }
    }

    func applyTransaction(_ transaction: CoreDomain.Transaction) {
        let accountId: String?
        let amount: Amount?
        switch transaction.type {
        case .expense, .transfer:
            accountId = transaction.fromAccountId
            amount = transaction.fromAmount
        case .income:
            accountId = transaction.toAccountId
            amount = transaction.toAmount
        }
        apply(FormFields(
            type: transaction.type,
            description: transaction.description,
            amount: amount,
            accountId: accountId,
            toAccountId: transaction.type == .transfer ? transaction.toAccountId : nil,
            categoryId: transaction.categoryId
        ))
    }

    /// Sets the form's fields; `type` first, because changing it clears the category.
    func apply(_ fields: FormFields) {
        if let type = fields.type { self.type = type }
        if let description = fields.description { self.description = description }
        if let amount = fields.amount { self.amount = amount.magnitude.plainString() }
        if let accountId = fields.accountId { fromAccountId = accountId }
        toAccountId = fields.toAccountId
        categoryId = fields.categoryId
        updateCategoryRowViewModel()
        updateAccountRowViewModels()
    }

    func nextFavoriteOrder() async throws -> Int {
        let existingFavorites = try await deps.getFavoritesUseCase.execute()
        return (existingFavorites.map(\.order).max() ?? -1) + 1
    }

    func updateCategoryRowViewModel() {
        if let categoryId, let category = categories.first(where: { $0.id == categoryId }) {
            categoryRowViewModel.state = .loaded(
                icon: category.icon,
                title: category.name,
                colorHex: nil
            )
        } else {
            categoryRowViewModel.state = .empty(placeholder: Strings.Common.category)
        }
    }

    func updateAccountRowViewModels() {
        fromAccountRowViewModel.state = rowState(accountId: fromAccountId, placeholder: Strings.Favorites.formAccount)
        toAccountRowViewModel.state = rowState(accountId: toAccountId, placeholder: Strings.Common.favoriteToAccount)
    }

    func rowState(accountId: String?, placeholder: String) -> SelectionRowViewModel.State {
        guard let accountId, let account = accounts.first(where: { $0.id == accountId }) else {
            return .empty(placeholder: placeholder)
        }
        return .loaded(icon: account.icon, title: account.name, colorHex: account.color)
    }
}

// MARK: - FormFields

/// The values a favorite, a prefill or a transaction puts into the form; `nil` keeps the default.
private struct FormFields {
    let type: TransactionType?
    let description: String?
    let amount: Amount?
    let accountId: String?
    let toAccountId: String?
    let categoryId: String?
}
