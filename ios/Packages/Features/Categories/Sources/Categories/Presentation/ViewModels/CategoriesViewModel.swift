import CategoriesApi
import CombineCompat
import CoreDomain
import CoreUtilities
import Foundation

/// State and actions of the categories list.
@MainActor
public final class CategoriesViewModel: ObservableObject {
    // MARK: - Public Variables

    @Published public private(set) var state: CategoriesViewState = .idle
    @Published public var selectedType: CategoryType = .expense {
        didSet {
            guard case .manage = displayMode else { return }
            guard oldValue != selectedType else { return }
            applyDisplayedCategories()
        }
    }

    @Published public var searchText = "" {
        didSet { applyDisplayedCategories() }
    }
    @Published public var isReordering = false {
        didSet {
            if isReordering { searchText = "" }
            applyDisplayedCategories()
        }
    }

    public let displayMode: CategoriesListDisplayMode

    // MARK: - Constructors

    nonisolated public init(
        observeCategoriesUseCase: ObserveCategoriesUseCase,
        deleteCategoryUseCase: DeleteCategoryUseCase,
        userDefaultsStorage: UserDefaultsStorageProtocol = UserDefaultsStorage(),
        displayMode: CategoriesListDisplayMode = .manage
    ) {
        self.observeCategoriesUseCase = observeCategoriesUseCase
        self.deleteCategoryUseCase = deleteCategoryUseCase
        self.userDefaultsStorage = userDefaultsStorage
        self.displayMode = displayMode
        Task { @MainActor in
            loadCategories()
        }
    }

    // MARK: - Public Methods

    /// Type for a new category from the empty-state CTA: the selected type while managing. Selection
    /// lists offer no Add, so there it is only the caller's configured type.
    public var newCategoryShortcutType: CategoryType {
        switch displayMode {
        case .manage:
            return selectedType
        case .selection(_, let shortcut, _):
            return shortcut
        }
    }

    /// Collapsing applies only while browsing: reorder mode and search show every subcategory.
    public func isCollapsed(id: String) -> Bool {
        !isReordering && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && collapsedIds.contains(id)
    }

    public func toggleCollapsed(id: String) {
        guard !isReordering else { return }
        if collapsedIds.contains(id) {
            collapsedIds.remove(id)
        } else {
            collapsedIds.insert(id)
        }
        userDefaultsStorage.collapsedCategoryIds = collapsedIds
    }

    public func loadCategories() {
        guard !isSubscribed else { return }
        isSubscribed = true
        collapsedIds = userDefaultsStorage.collapsedCategoryIds
        order = userDefaultsStorage.categoryOrder
        state = .loading

        // TODO(KEEP-136): read the stream with `for await` once this view model is @Observable.
        let categoriesUseCase = observeCategoriesUseCase
        AnyPublisher.following { categoriesUseCase.execute() }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] categories in
                guard let self else { return }
                self.allCategories = categories
                self.applyDisplayedCategories()
                Logger.shared.info("Categories updated: \(categories.count) items")
            }
            .store(in: &cancellables)
    }

    public func deleteCategory(id: String) {
        Task {
            do {
                try await deleteCategoryUseCase.execute(id: id)
                order.removeValue(forKey: id)
                userDefaultsStorage.categoryOrder = order
                Logger.shared.info("Deleted category: \(id)")
            } catch {
                state = .error(error.localizedDescription)
                Logger.shared.error("Failed to delete category: \(error)")
            }
        }
    }

    public func getCategory(by id: String) -> SpendingCategory? {
        allCategories.first { $0.id == id }
    }

    /// Moves a category to a new position before another category. Only siblings of the
    /// same parent (roots share the `nil` parent) can be reordered; invalid drops are ignored.
    public func moveCategory(id: String, before targetId: String) {
        guard id != targetId,
              let source = allCategories.first(where: { $0.id == id }),
              let target = allCategories.first(where: { $0.id == targetId }),
              source.parentCategoryId == target.parentCategoryId
        else { return }

        var ids = sortedSiblings(parentId: source.parentCategoryId).map(\.id)
        guard let fromIndex = ids.firstIndex(of: id),
              let targetIndex = ids.firstIndex(of: targetId)
        else { return }
        // Position `id` immediately before `targetId` (target shifts left if `id` was before it).
        let destination = fromIndex < targetIndex ? targetIndex - 1 : targetIndex
        move(&ids, from: fromIndex, to: destination)

        applyReorder(parentId: source.parentCategoryId, newOrder: ids)
    }

    /// Reorders whole root sections. `from`/`to` are indices into the currently displayed
    /// sections (`state`), matching the collection view's section indices.
    public func moveSection(from: Int, to: Int) {
        guard case .loaded(let sections) = state else { return }
        var ids = sections.map(\.id)
        guard move(&ids, from: from, to: to) else { return }
        applyReorder(parentId: nil, newOrder: ids)
    }

    /// Reorders the children of one section. `from`/`to` are indices into that section's
    /// displayed `children` (the collection view's item indices within the section, minus the
    /// root row).
    public func moveChild(sectionId: String, from: Int, to: Int) {
        guard case .loaded(let sections) = state,
              let section = sections.first(where: { $0.id == sectionId }),
              section.children.indices.contains(from)
        else { return }
        let movedId = section.children[from].id
        var displayed = section.children.map(\.id)
        guard move(&displayed, from: from, to: to) else { return }
        // The displayed children are flattened depth-first and may include legacy grandchildren
        // (re-leveled to 1). Reorder within the moved row's *actual* sibling scope so a grandchild
        // reorders among its own parent's children instead of corrupting the root's direct-children
        // order. For the normal 2-level case this scope is exactly the section's direct children.
        guard let parentId = allCategories.first(where: { $0.id == movedId })?.parentCategoryId
        else { return }
        let siblingIds = Set(sortedSiblings(parentId: parentId).map(\.id))
        let newOrder = displayed.filter { siblingIds.contains($0) }
        applyReorder(parentId: parentId, newOrder: newOrder)
    }

    // MARK: - Private Variables

    private let observeCategoriesUseCase: ObserveCategoriesUseCase
    private let deleteCategoryUseCase: DeleteCategoryUseCase
    private let userDefaultsStorage: UserDefaultsStorageProtocol
    private var cancellables = Set<AnyCancellable>()
    private var allCategories: [SpendingCategory] = []
    private var order: [String: Int] = [:]
    private var isSubscribed = false
    @Published private var collapsedIds: Set<String> = []
}

// MARK: - Private Methods

private extension CategoriesViewModel {
    func categoriesMatchingDisplayMode() -> [SpendingCategory] {
        switch displayMode {
        case .manage:
            return allCategories.filter { $0.type == selectedType }
        case let .selection(filter, _, excludedIds):
            let hidden = withDescendants(excludedIds)
            return allCategories.filter { category in
                !hidden.contains(category.id) && (filter == nil || category.type == filter)
            }
        }
    }

    /// `ids` plus every category below them, so excluding a root hides its whole subtree.
    func withDescendants(_ ids: Set<String>) -> Set<String> {
        guard !ids.isEmpty else { return [] }
        var result = ids
        var frontier = ids
        while !frontier.isEmpty {
            let children = allCategories.filter { child in
                child.parentCategoryId.map(frontier.contains) == true && !result.contains(child.id)
            }
            frontier = Set(children.map(\.id))
            result.formUnion(frontier)
        }
        return result
    }

    func applyDisplayedCategories() {
        let sections = buildSections()
        state = .loaded(sections)
    }

    /// Categories sharing `parentId`, sorted by the persisted order (missing ids appended by name).
    func sortedSiblings(parentId: String?) -> [SpendingCategory] {
        allCategories
            .filter { $0.parentCategoryId == parentId }
            .sorted { lhs, rhs in
                let lhsOrder = order[lhs.id] ?? Int.max
                let rhsOrder = order[rhs.id] ?? Int.max
                if lhsOrder != rhsOrder { return lhsOrder < rhsOrder }
                return lhs.name < rhs.name
            }
    }

    func buildSections() -> [CategorySectionViewModel] {
        let sourceIds = Set(categoriesMatchingDisplayMode().map(\.id))
        return sortedSiblings(parentId: nil)
            .filter { sourceIds.contains($0.id) }
            .compactMap { root in
                let children = flattenedChildren(of: root, sourceIds: sourceIds)
                let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                let rootMatches = query.isEmpty || root.name.localizedStandardContains(query)
                let matchingChildren = rootMatches
                    ? children
                    : children.filter { $0.name.localizedStandardContains(query) }
                guard rootMatches || !matchingChildren.isEmpty else { return nil }
                return CategorySectionViewModel(
                    root: CategoryRowViewModel(from: root, level: 0),
                    children: matchingChildren
                )
            }
    }

    /// A root's descendants, each displayed at level 1 (2-level hierarchy). Any legacy
    /// grandchildren are re-leveled here too so no category is hidden; depth-first by order.
    func flattenedChildren(
        of root: SpendingCategory,
        sourceIds: Set<String>
    ) -> [CategoryRowViewModel] {
        var result: [CategoryRowViewModel] = []
        func walk(parentId: String) {
            for child in sortedSiblings(parentId: parentId) where sourceIds.contains(child.id) {
                result.append(CategoryRowViewModel(from: child, level: 1))
                walk(parentId: child.id)
            }
        }
        walk(parentId: root.id)
        return result
    }

    /// Rewrites the persisted order for one sibling scope so the given `ids` take that
    /// sequence, while siblings not in `ids` keep their relative slots. Persists + rebuilds.
    func applyReorder(parentId: String?, newOrder ids: [String]) {
        let full = sortedSiblings(parentId: parentId)
        let moving = Set(ids)
        let byId = Dictionary(uniqueKeysWithValues: full.map { ($0.id, $0) })
        let reordered = ids.compactMap { byId[$0] }
        var cursor = 0
        var result: [SpendingCategory] = []
        for category in full {
            if moving.contains(category.id) {
                if cursor < reordered.count {
                    result.append(reordered[cursor])
                    cursor += 1
                }
            } else {
                result.append(category)
            }
        }
        for (index, category) in result.enumerated() {
            order[category.id] = index
        }
        userDefaultsStorage.categoryOrder = order
        applyDisplayedCategories()
    }

    /// Moves an element within `ids` from `from` to `to` (clamped). Returns false if invalid.
    ///
    /// Rebuilds the array by index rather than calling `remove(at:)`, which is ambiguous here
    /// because CoreUtilities overloads `Array.remove(at:)`.
    @discardableResult
    func move(_ ids: inout [String], from: Int, to: Int) -> Bool {
        guard ids.indices.contains(from), to >= 0, to <= ids.count else { return false }
        let moved = ids[from]
        var remaining = ids.indices.filter { $0 != from }.map { ids[$0] }
        remaining.insert(moved, at: min(to, remaining.count))
        ids = remaining
        return true
    }
}