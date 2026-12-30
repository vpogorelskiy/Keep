import Foundation

/// View model for a root category's section: the root row plus its (re-leveled) descendants.
///
/// With the 2-level hierarchy, `children` are the root's direct children; any legacy
/// grandchildren are re-leveled and included here too. `id` is the root category id.
public struct CategorySectionViewModel: Identifiable, Equatable {
    // MARK: - Public Variables

    public let root: CategoryRowViewModel
    public let children: [CategoryRowViewModel]

    public var id: String { root.id }

    /// Root row followed by its children, flattened depth-first (what the list renders).
    public var rows: [CategoryRowViewModel] { [root] + children }

    // MARK: - Constructors

    public init(root: CategoryRowViewModel, children: [CategoryRowViewModel]) {
        self.root = root
        self.children = children
    }
}
