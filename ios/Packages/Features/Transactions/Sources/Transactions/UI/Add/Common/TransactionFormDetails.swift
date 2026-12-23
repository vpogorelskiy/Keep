import AccountsApi
import Assets
import CategoriesApi
import CombineCompat
import CoreDomain
import CoreUI
import CoreUtilities
import Foundation
import Observation
import TagsApi

public protocol TransactionFormDetailsDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var getRecentTagsUseCase: GetRecentTagsUseCase { get }
    var recordTagUsageUseCase: RecordTagUsageUseCase { get }
    var getTagsUseCase: GetTagsUseCase { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
}

/// What the plain and the split form have in common.
///
/// That is the fields both show and save, and the accounts, categories and tags those are picked
/// from. Both forms hold the same instance, so a change made in one, or in the sheet's header (the
/// date), is there in the other without copying.
@MainActor
@Observable
final class TransactionFormDetails {
    typealias Deps = TransactionFormDetailsDeps

    // MARK: - Public Variables

    struct Fields: Equatable {
        var date = Date()
        var accountId: String?
        var tags: [String] = []
        var notes = ""
        var description = ""
    }

    private(set) var fields = Fields()
    private(set) var accounts: [Account] = []
    private(set) var categories: [SpendingCategory] = []
    private(set) var tagChips: [TagChipState] = []

    var hasReceivedLookups: Bool {
        didReceiveAccounts && didReceiveCategories
    }

    var currency: String {
        currency(ofAccount: fields.accountId)
    }

    var accountRow: SelectionRowViewModel.State {
        accountRow(accountId: fields.accountId)
    }

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
        recentTags = deps.getRecentTagsUseCase.execute()
        rebuildTagChips()
    }

    // MARK: - Public Methods

    /// Changes fields. `change` must not read `fields`.
    func update(_ change: (inout Fields) -> Void) {
        change(&fields)
        rebuildTagChips()
    }

    /// Tags picked by the user or a prefill: normalized, and suggested first from now on.
    func setTags(_ newTags: [String]) {
        let sorted = TagName.normalized(newTags).sorted()
        recentTags = sorted.reversed() + recentTags.filter { !sorted.contains($0) }
        update { $0.tags = sorted }
    }

    func toggleTag(_ tag: String) {
        let tags = fields.tags
        setTags(tags.contains(tag) ? tags.filter { $0 != tag } : tags + [tag])
    }

    /// Keeps the categories up to date until the calling task is cancelled.
    func observeCategories() async {
        // TODO(KEEP-136): read the stream itself once the use case returns one.
        for await categories in deps.observeCategoriesUseCase.execute().updates() {
            self.categories = categories
            didReceiveCategories = true
        }
    }

    /// Keeps the accounts up to date until the calling task is cancelled.
    ///
    /// - Parameter onChange: Called after each change. An account that is gone is already replaced in `fields`,
    ///   unless there are no accounts at all.
    func observeAccounts(onChange: @MainActor () -> Void) async {
        for await accounts in deps.observeAccountsUseCase.execute() {
            self.accounts = accounts
            didReceiveAccounts = true
            // Also replaces an account that no longer exists (a stale favorite or prefill).
            if !accounts.isEmpty, !isExistingAccount(fields.accountId) {
                let lastUsed = deps.userDefaultsStorage.lastUsedAccountId
                fields.accountId = isExistingAccount(lastUsed) ? lastUsed : accounts.first?.id
            }
            onChange()
        }
    }

    /// Loads every tag for the suggestions, once. A cancelled load runs again on the next call.
    func loadTags() async {
        guard !hasLoadedTags else { return }
        do {
            allTags = try await deps.getTagsUseCase.execute().map(\.name)
            rebuildTagChips()
        } catch is CancellationError {
            // The form was covered or closed; the next appearance loads them.
            Logger.shared.info("[TransactionFormDetails] Loading tags cancelled")
            return
        } catch {
            Logger.shared.error("Failed to load tags: \(error.localizedDescription)")
        }
        hasLoadedTags = true
    }

    func resolvedAccountId(_ accountId: String?) -> String? {
        guard didReceiveAccounts else {
            guard let accountId, !accountId.isEmpty else { return deps.userDefaultsStorage.defaultAccountId }
            return accountId
        }
        return [accountId, deps.userDefaultsStorage.defaultAccountId, deps.userDefaultsStorage.lastUsedAccountId]
            .first { isExistingAccount($0) } ?? accounts.first?.id
    }

    func isExistingAccount(_ accountId: String?) -> Bool {
        guard let accountId else { return false }
        return accounts.contains { $0.id == accountId }
    }

    func currency(ofAccount accountId: String?) -> String {
        accounts.first { $0.id == accountId }?.currencyCode ?? ""
    }

    func accountRow(accountId: String?) -> SelectionRowViewModel.State {
        if let accountId, let account = accounts.first(where: { $0.id == accountId }) {
            return .loaded(icon: account.icon, title: account.name, colorHex: account.color)
        }
        return .empty(placeholder: Strings.Transactions.formNoAccount)
    }

    func makeFormBuilder(
        type: TransactionType,
        isEditing: Bool
    ) -> TransactionFormBuilder {
        TransactionFormBuilder(
            type: type,
            date: fields.date,
            tags: fields.tags,
            description: fields.description,
            notes: fields.notes,
            createdBy: isEditing ? nil : deps.userDefaultsStorage.sharingUserName
        )
    }

    func recordUse() {
        var storage = deps.userDefaultsStorage
        storage.lastUsedAccountId = fields.accountId
        deps.recordTagUsageUseCase.execute(tags: fields.tags)
    }

    // MARK: - Private Variables

    @ObservationIgnored private var allTags: [String] = []
    @ObservationIgnored private var recentTags: [String] = []
    @ObservationIgnored private var hasLoadedTags = false
    private var didReceiveAccounts = false
    private var didReceiveCategories = false
    private let deps: Deps
}

// MARK: - Private Methods

private extension TransactionFormDetails {
    func rebuildTagChips() {
        tagChips = TagChipState.row(selected: fields.tags, recent: recentTags, all: allTags)
    }
}
