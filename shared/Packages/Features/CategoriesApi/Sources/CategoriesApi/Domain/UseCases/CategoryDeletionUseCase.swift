import CoreDomain
import Foundation

/// What deleting a category affects, shown in the Delete Category sheet before confirming.
public struct CategoryDeletionPreview {
    // MARK: - Public Variables

    public let category: SpendingCategory
    public let subcategoryCount: Int
    public let transactionCount: Int
    public let destinations: [SpendingCategory]
    public let defaultDestinationId: String?

    // MARK: - Constructors

    public init(
        category: SpendingCategory,
        subcategoryCount: Int,
        transactionCount: Int,
        destinations: [SpendingCategory],
        defaultDestinationId: String?
    ) {
        self.category = category
        self.subcategoryCount = subcategoryCount
        self.transactionCount = transactionCount
        self.destinations = destinations
        self.defaultDestinationId = defaultDestinationId
    }
}

/// The minimum data needed to restore a deletion without overwriting subsequent transaction edits.
public struct CategoryDeletionSnapshot {
    // MARK: - Public Variables

    public let category: SpendingCategory
    public let categories: [SpendingCategory]
    public let transactionCategoryIds: [String: String]
    public let destinationId: String?
    /// Budget plan lines of the deleted categories, restored by Undo.
    public let budgetLines: [BudgetLine]

    // MARK: - Constructors

    public init(
        category: SpendingCategory,
        categories: [SpendingCategory],
        transactionCategoryIds: [String: String],
        destinationId: String?,
        budgetLines: [BudgetLine] = []
    ) {
        self.category = category
        self.categories = categories
        self.transactionCategoryIds = transactionCategoryIds
        self.destinationId = destinationId
        self.budgetLines = budgetLines
    }
}

/// Deletes a category with its subcategories, moving or unlinking their transactions, and undoes it.
@MainActor
public protocol CategoryDeletionUseCase {
    func preview(id: String) async throws -> CategoryDeletionPreview
    func execute(id: String, destinationId: String?) async throws -> CategoryDeletionSnapshot
    func undo(_ snapshot: CategoryDeletionSnapshot) async throws
}
