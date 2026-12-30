import CoreDomain
import Foundation

/// Amounts per category over the category tree: what was assigned to a category itself, and what
/// its whole subtree adds up to.
struct CategoryAmountTree {
    // MARK: - Constructors

    /// - Parameter ownAmounts: signed amounts per the transaction's own category (any level).
    init(
        categories: [SpendingCategory],
        ownAmounts: [String: Decimal]
    ) {
        self.ownAmounts = ownAmounts
        self.childrenByParent = Dictionary(grouping: categories.filter { $0.parentCategoryId != nil }) {
            $0.parentCategoryId ?? ""
        }
        .mapValues { $0.map(\.id) }
    }

    // MARK: - Public Methods

    /// Assigned to the category itself, not to any of its subcategories.
    func ownAmount(of categoryId: String) -> Decimal {
        ownAmounts[categoryId] ?? 0
    }

    /// The category and all its descendants.
    func subtreeAmount(of categoryId: String) -> Decimal {
        children(of: categoryId).reduce(ownAmount(of: categoryId)) { $0 + subtreeAmount(of: $1) }
    }

    /// All descendants, without the category's own amount.
    func descendantsAmount(of categoryId: String) -> Decimal {
        subtreeAmount(of: categoryId) - ownAmount(of: categoryId)
    }

    /// The category and the ids of all its descendants.
    func subtreeIds(of categoryId: String) -> Set<String> {
        children(of: categoryId).reduce(into: [categoryId]) { $0.formUnion(subtreeIds(of: $1)) }
    }

    // MARK: - Private Variables

    private let ownAmounts: [String: Decimal]
    private let childrenByParent: [String: [String]]
}

// MARK: - Private Methods

private extension CategoryAmountTree {
    func children(of categoryId: String) -> [String] {
        childrenByParent[categoryId] ?? []
    }
}
