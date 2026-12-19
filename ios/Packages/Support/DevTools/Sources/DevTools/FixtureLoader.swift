import CoreDomain
import CoreUtilities
import Foundation
import StorageApi

/// What a fixture load added; everything else in the fixture was already in the store.
public struct FixtureLoadResult: Equatable {
    var categoriesAdded = 0
    var accountsAdded = 0
    var transactionsAdded = 0
    var favoritesAdded = 0
    var recurringRulesAdded = 0
    var draftsAdded = 0
    var skipped = 0

    var summary: String {
        let added = [
            (transactionsAdded, "transactions"),
            (accountsAdded, "accounts"),
            (categoriesAdded, "categories"),
            (favoritesAdded, "favorites"),
            (recurringRulesAdded, "recurring rules"),
            (draftsAdded, "drafts")
        ]
        .filter { $0.0 > 0 }
        .map { "\($0.0) \($0.1)" }
        let addedText = added.isEmpty ? "nothing new" : added.joined(separator: ", ")
        return skipped > 0 ? "\(addedText) added, \(skipped) already present" : "\(addedText) added"
    }
}

public protocol FixtureLoading {
    func load(named name: String) async throws -> FixtureLoadResult
}

/// Loads a `DataFixture` from this package's resources into the current store through the repositories.
///
/// It works like `LocalStoreHydrationService.seedDefaultData()`: items whose id is already stored are skipped,
/// and ids deleted earlier are restored first so the document accepts them again. It is safe to run on a
/// store that already has data, and repeatable. After adding recurring rules it runs the occurrence generator,
/// so their due days become drafts right away.
final class FixtureLoader: FixtureLoading {
    // MARK: - Constructors

    init(
        accountRepository: AccountRepository,
        categoryRepository: CategoryRepository,
        transactionRepository: TransactionRepository,
        favoriteRepository: FavoriteRepository,
        tagRepository: TagRepository,
        recurringRuleRepository: RecurringRuleRepository,
        draftRepository: DraftRepository,
        budgetLineRepository: BudgetLineRepository,
        merchantCategoryRepository: MerchantCategoryRepository,
        documentStorage: SyncableStorageProtocol,
        generateRecurringOccurrences: @escaping () async -> Void,
        bundle: Bundle = .module,
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.accountRepository = accountRepository
        self.categoryRepository = categoryRepository
        self.transactionRepository = transactionRepository
        self.favoriteRepository = favoriteRepository
        self.tagRepository = tagRepository
        self.recurringRuleRepository = recurringRuleRepository
        self.draftRepository = draftRepository
        self.budgetLineRepository = budgetLineRepository
        self.merchantCategoryRepository = merchantCategoryRepository
        self.documentStorage = documentStorage
        self.generateRecurringOccurrences = generateRecurringOccurrences
        self.bundle = bundle
        self.calendar = calendar
        self.now = now
    }

    // MARK: - Public Methods

    func load(named name: String) async throws -> FixtureLoadResult {
        let fixture = try Self.fixture(named: name, in: bundle)

        let existingAccounts = Set(try await accountRepository.getAccounts().map(\.id))
        let existingCategories = Set(try await categoryRepository.getCategories().map(\.id))
        let existingFavorites = Set(try await favoriteRepository.getFavorites().map(\.id))
        let existingRules = Set(try await recurringRuleRepository.getRules().map(\.id))
        let existingDrafts = Set(try await draftRepository.getDrafts().map(\.id))
        let resolved = try fixture.resolve(now: now(), calendar: calendar, existingAccountIds: existingAccounts)
        let existingTransactions = Set(
            try await transactionRepository.getTransactions(ids: resolved.transactions.map(\.id)).map(\.id)
        )

        let categories = resolved.categories.filter { !existingCategories.contains($0.id) }
        let accounts = resolved.accounts.filter { !existingAccounts.contains($0.id) }
        let transactions = resolved.transactions.filter { !existingTransactions.contains($0.id) }
        let favorites = resolved.favorites.filter { !existingFavorites.contains($0.id) }
        let recurringRules = resolved.recurringRules.filter { !existingRules.contains($0.id) }
        let drafts = resolved.drafts.filter { !existingDrafts.contains($0.id) }

        try await documentStorage.restoreDeleted(ids: categories.map(\.id), type: SpendingCategory.self)
        try await categoryRepository.createCategories(categories)
        try await documentStorage.restoreDeleted(ids: accounts.map(\.id), type: Account.self)
        try await accountRepository.createAccounts(accounts)
        try await documentStorage.restoreDeleted(ids: transactions.map(\.id), type: Transaction.self)
        if !transactions.isEmpty {
            try await transactionRepository.performBatch(transactions.map { .create($0) })
        }
        // Favorites are local-only (not in the document), so there is nothing to restore.
        for favorite in favorites {
            try await favoriteRepository.createFavorite(favorite)
        }
        for tag in resolved.tags {
            try await tagRepository.addTag(tag)
        }
        let sharedRuleIds = recurringRules.filter { $0.scope == .shared }.map(\.id)
        try await documentStorage.restoreDeleted(ids: sharedRuleIds, type: RecurringRule.self)
        for rule in recurringRules {
            try await recurringRuleRepository.saveRule(rule)
        }
        // Drafts are local-only, like favorites.
        for draft in drafts {
            try await draftRepository.saveDraft(draft)
        }
        if !recurringRules.isEmpty {
            await generateRecurringOccurrences()
        }
        // The repository restores tombstoned line ids before writing them.
        let budgetLines = fixture.budgetLines.compactMap(\.line)
        if !budgetLines.isEmpty {
            try await budgetLineRepository.saveBudgetLines(budgetLines, deletingIds: [])
        }
        // Also restores tombstoned ids before writing.
        for mapping in fixture.merchantCategories.compactMap(\.mapping) {
            try await merchantCategoryRepository.saveMerchantCategory(mapping)
        }

        // Count transactions as the list shows them: a split once, not once per part.
        let topLevelTransactions = SplitCounting.listRows(resolved.transactions)
        let topLevelAdded = SplitCounting.listRows(transactions)
        let total = resolved.categories.count + resolved.accounts.count
            + topLevelTransactions + resolved.favorites.count
            + resolved.recurringRules.count + resolved.drafts.count
        let added = categories.count + accounts.count + topLevelAdded + favorites.count
            + recurringRules.count + drafts.count
        let result = FixtureLoadResult(
            categoriesAdded: categories.count,
            accountsAdded: accounts.count,
            transactionsAdded: topLevelAdded,
            favoritesAdded: favorites.count,
            recurringRulesAdded: recurringRules.count,
            draftsAdded: drafts.count,
            skipped: total - added
        )
        Logger.shared.info("[FixtureLoader] Loaded fixture '\(name)': \(result.summary)")
        return result
    }

    /// Fixture names found in `bundle` (file names without `.fixture.json`), sorted.
    static func availableFixtureNames(in bundle: Bundle = .module) -> [String] {
        (bundle.urls(forResourcesWithExtension: Constants.fileExtension, subdirectory: nil) ?? [])
            .map(\.lastPathComponent)
            .filter { $0.hasSuffix(Constants.fileSuffix) }
            .map { String($0.dropLast(Constants.fileSuffix.count)) }
            .sorted()
    }

    /// The fixture to load: a bundled fixture's name, or the absolute path of a `.fixture.json` file.
    ///
    /// The App Store screenshots generate one file per language; the simulator reads the Mac's file system.
    static func fixture(named name: String, in bundle: Bundle = .module) throws -> DataFixture {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("/"), trimmed.hasSuffix(Constants.fileSuffix) {
            let url = URL(fileURLWithPath: trimmed)
            guard FileManager.default.fileExists(atPath: url.path) else { throw FixtureError.fixtureNotFound(trimmed) }
            return try JSONDecoder().decode(DataFixture.self, from: Data(contentsOf: url))
        }
        guard !trimmed.isEmpty, !trimmed.contains("/"),
              let url = bundle.url(forResource: trimmed + Constants.nameSuffix, withExtension: Constants.fileExtension) else {
            throw FixtureError.fixtureNotFound(trimmed)
        }
        return try JSONDecoder().decode(DataFixture.self, from: Data(contentsOf: url))
    }

    // MARK: - Private Variables

    private let budgetLineRepository: BudgetLineRepository
    private let merchantCategoryRepository: MerchantCategoryRepository

    private let accountRepository: AccountRepository
    private let categoryRepository: CategoryRepository
    private let transactionRepository: TransactionRepository
    private let favoriteRepository: FavoriteRepository
    private let tagRepository: TagRepository
    private let recurringRuleRepository: RecurringRuleRepository
    private let draftRepository: DraftRepository
    private let documentStorage: SyncableStorageProtocol
    private let generateRecurringOccurrences: () async -> Void
    private let bundle: Bundle
    private let calendar: Calendar
    private let now: () -> Date

    private enum Constants {
        /// `.process("Resources")` flattens folders, so fixtures are told apart by this suffix.
        static let nameSuffix = ".fixture"
        static let fileExtension = "json"
        static let fileSuffix = nameSuffix + "." + fileExtension
    }
}
