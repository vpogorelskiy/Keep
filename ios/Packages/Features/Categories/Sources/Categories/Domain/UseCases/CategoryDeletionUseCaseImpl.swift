import CategoriesApi
import CoreDomain
import CoreUtilities
import Foundation

@MainActor
public protocol CategoryDeletionUseCaseImplDeps {
    var categoryRepository: CategoryRepository { get }
    var transactionRepository: TransactionRepository { get }
    var budgetLineRepository: BudgetLineRepository { get }
}

/// Coordinates repository batches and compensates partial failure across the repositories. The
/// deleted categories' budget lines go with them and come back on Undo (ADR 0042).
/// A shared instance prevents two deletion/undo operations from interleaving.
@MainActor
public final class CategoryDeletionUseCaseImpl: CategoryDeletionUseCase {
    public typealias Deps = CategoryDeletionUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func preview(id: String) async throws -> CategoryDeletionPreview {
        let all = try await deps.categoryRepository.getCategories()
        guard let category = all.first(where: { $0.id == id }) else { throw CategoryDeletionFailure.categoryMissing }
        let removed = subtree(id: id, in: all)
        let ids = Set(removed.map(\.id))
        let affected = try await deps.transactionRepository.getTransactions(predicates: [.categoryIdIn(ids)])
        let destinations = all
            .filter { $0.type == category.type && !ids.contains($0.id) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return CategoryDeletionPreview(
            category: category,
            subcategoryCount: removed.count - 1,
            transactionCount: affected.count,
            destinations: destinations,
            defaultDestinationId: destinations.first { $0.id == category.parentCategoryId }?.id
        )
    }

    public func execute(id: String, destinationId: String?) async throws -> CategoryDeletionSnapshot {
        guard !isMutating else { throw CategoryDeletionFailure.operationInProgress }
        isMutating = true
        defer { isMutating = false }
        let all = try await deps.categoryRepository.getCategories()
        guard let category = all.first(where: { $0.id == id }) else { throw CategoryDeletionFailure.categoryMissing }
        let removed = subtree(id: id, in: all)
        let ids = Set(removed.map(\.id))
        if let destinationId {
            let isValid = all.contains { $0.id == destinationId && $0.type == category.type && !ids.contains($0.id) }
            guard isValid else { throw CategoryDeletionFailure.invalidDestination }
        }
        let affected = try await deps.transactionRepository.getTransactions(predicates: [.categoryIdIn(ids)])
        let links = Dictionary(uniqueKeysWithValues: affected.compactMap { transaction in
            transaction.categoryId.map { (transaction.id, $0) }
        })
        let budgetLines = try await deps.budgetLineRepository.getBudgetLines()
            .filter { $0.kind == .category && ids.contains($0.categoryId ?? "") }
        let snapshot = CategoryDeletionSnapshot(
            category: category,
            categories: removed,
            transactionCategoryIds: links,
            destinationId: destinationId,
            budgetLines: budgetLines
        )
        do {
            try await deps.transactionRepository.performBatch(affected.map {
                .reassignCategory(id: $0.id, expectedCategoryId: $0.categoryId, replacementCategoryId: destinationId)
            })
            // The move skips rows that changed since the fetch, and new ones may have appeared.
            let stillLinked = try await deps.transactionRepository.getTransactions(predicates: [.categoryIdIn(ids)])
            guard stillLinked.isEmpty else { throw CategoryDeletionFailure.transactionsChanged }
            if !budgetLines.isEmpty {
                try await deps.budgetLineRepository.saveBudgetLines([], deletingIds: budgetLines.map(\.id))
            }
            try await deps.categoryRepository.deleteCategories(ids: removed.reversed().map(\.id))
            return snapshot
        } catch {
            let originalError = error
            do {
                try await restoreMissingCategories(snapshot.categories)
                try await restoreLinks(snapshot)
                try await restoreBudgetLines(snapshot)
            } catch {
                Logger.shared.error("Category deletion failed (\(originalError)) and its rollback failed too: \(error)")
                throw CategoryDeletionFailure.recoveryFailed(original: originalError, recovery: error)
            }
            throw originalError
        }
    }

    public func undo(_ snapshot: CategoryDeletionSnapshot) async throws {
        guard !isMutating else { throw CategoryDeletionFailure.operationInProgress }
        isMutating = true
        defer { isMutating = false }
        // Restore parents before children, then only modify links that still have our destination.
        try await restoreMissingCategories(snapshot.categories)
        try await restoreLinks(snapshot)
        try await restoreBudgetLines(snapshot)
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var isMutating = false
}

// MARK: - Private Methods

private extension CategoryDeletionUseCaseImpl {
    func restoreMissingCategories(_ values: [SpendingCategory]) async throws {
        let existing = Set(try await deps.categoryRepository.getCategories().map(\.id))
        let missing = values.filter { !existing.contains($0.id) }
        if !missing.isEmpty { try await deps.categoryRepository.restoreCategories(missing) }
    }

    func restoreLinks(_ snapshot: CategoryDeletionSnapshot) async throws {
        let updates: [TransactionBatchOperation] = snapshot.transactionCategoryIds.map { id, original in
            .reassignCategory(id: id, expectedCategoryId: snapshot.destinationId, replacementCategoryId: original)
        }
        if !updates.isEmpty { try await deps.transactionRepository.performBatch(updates) }
    }

    /// Writes back the lines that are missing now (restoring their tombstones).
    func restoreBudgetLines(_ snapshot: CategoryDeletionSnapshot) async throws {
        guard !snapshot.budgetLines.isEmpty else { return }
        let existing = Set(try await deps.budgetLineRepository.getBudgetLines().map(\.id))
        let missing = snapshot.budgetLines.filter { !existing.contains($0.id) }
        if !missing.isEmpty { try await deps.budgetLineRepository.saveBudgetLines(missing, deletingIds: []) }
    }

    func subtree(id: String, in all: [SpendingCategory]) -> [SpendingCategory] {
        var result: [SpendingCategory] = []
        var visited = Set<String>()
        func visit(_ id: String) {
            guard visited.insert(id).inserted, let value = all.first(where: { $0.id == id }) else { return }
            result.append(value)
            for child in all where child.parentCategoryId == id { visit(child.id) }
        }
        visit(id)
        return result
    }
}
