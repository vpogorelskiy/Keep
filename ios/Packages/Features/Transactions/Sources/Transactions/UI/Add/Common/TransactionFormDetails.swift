import AccountsApi
import Assets
import CategoriesApi
import Combine
import CombineCompat
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import Foundation
import TagsApi

public protocol TransactionFormDetailsDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var getRecentTagsUseCase: GetRecentTagsUseCase { get }
    var recordTagUsageUseCase: RecordTagUsageUseCase { get }
    var getTagsUseCase: GetTagsUseCase { get }
}

/// What the plain and the split form have in common.
///
/// That is the fields both show and save, and the accounts, categories and tags those are picked
/// from. Both forms hold the same instance, so a change made in one, or in the sheet's header (the
/// date), is there in the other without copying.
@MainActor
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

    enum Change {
        case content
        /// The accounts: names, currencies, or one that is gone.
        case accounts
    }

    private(set) var fields = Fields()
    private(set) var accounts: [Account] = []
    private(set) var categories: [SpendingCategory] = []
    private(set) var tagChips: [TagChipState] = []

    let changes = PassthroughSubject<Change, Never>()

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
        observeLookups()
    }

    // MARK: - Public Methods

    /// Changes fields and tells both forms once. `change` must not read `fields`.
    func update(_ change: (inout Fields) -> Void) {
        change(&fields)
        rebuildTagChips()
        changes.send(.content)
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

    func loadTags() async {
        do {
            allTags = try await deps.getTagsUseCase.execute().map(\.name)
            rebuildTagChips()
        } catch {
            Logger.shared.error("Failed to load tags: \(error.localizedDescription)")
        }
    }

    func resolvedAccountId(_ accountId: String?) -> String? {
        guard didReceiveAccounts else {
            guard let accountId, !accountId.isEmpty else { return userDefaultsStorage.defaultAccountId }
            return accountId
        }
        return [accountId, userDefaultsStorage.defaultAccountId, userDefaultsStorage.lastUsedAccountId]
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
            createdBy: isEditing ? nil : userDefaultsStorage.sharingUserName
        )
    }

    func recordUse() {
        userDefaultsStorage.lastUsedAccountId = fields.accountId
        deps.recordTagUsageUseCase.execute(tags: fields.tags)
    }

    // MARK: - Private Variables

    private var allTags: [String] = []
    private var recentTags: [String] = []
    private var didReceiveAccounts = false
    private var didReceiveCategories = false
    private var cancellables = Set<AnyCancellable>()
    private let deps: Deps

    @Injected(\.userDefaultsStorage)
    private var userDefaultsStorage: UserDefaultsStorageProtocol
}

// MARK: - Private Methods

private extension TransactionFormDetails {
    func observeLookups() {
        deps.observeCategoriesUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] categories in
                guard let self else { return }
                self.categories = categories
                didReceiveCategories = true
                changes.send(.content)
            }
            .store(in: &cancellables)

        // TODO(KEEP-134): read the stream with `for await`.
        AnyPublisher.following { [deps] in deps.observeAccountsUseCase.execute() }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] accounts in
                guard let self else { return }
                self.accounts = accounts
                didReceiveAccounts = true
                // Also replaces an account that no longer exists (a stale favorite or prefill).
                if !accounts.isEmpty, !isExistingAccount(fields.accountId) {
                    let lastUsed = userDefaultsStorage.lastUsedAccountId
                    fields.accountId = isExistingAccount(lastUsed) ? lastUsed : accounts.first?.id
                }
                changes.send(.accounts)
            }
            .store(in: &cancellables)
    }

    func rebuildTagChips() {
        tagChips = TagChipState.row(selected: fields.tags, recent: recentTags, all: allTags)
    }
}
