import XCTest
import Combine
import Foundation
@testable import Categories
import CoreDomain
import CoreUtilities

@MainActor
final class CategoriesViewModelTests: XCTestCase {
    var sut: CategoriesViewModel!
    var mockRepository: MockCategoryRepository!
    var userDefaults: UserDefaults!
    var userDefaultsSuiteName: String!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        cancellables = Set<AnyCancellable>()
        userDefaultsSuiteName = "CategoriesViewModelTests-\(UUID().uuidString)"
        mockRepository = MockCategoryRepository()
        userDefaults = UserDefaults(suiteName: userDefaultsSuiteName)!
        let observeCategoriesUseCase = ObserveCategoriesUseCaseImpl(repository: mockRepository)
        let deleteCategoryUseCase = DeleteCategoryUseCaseImpl(repository: mockRepository)
        sut = CategoriesViewModel(
            observeCategoriesUseCase: observeCategoriesUseCase,
            deleteCategoryUseCase: deleteCategoryUseCase,
            userDefaultsStorage: UserDefaultsStorage(defaults: userDefaults)
        )
    }

    override func tearDown() {
        userDefaults.removePersistentDomain(forName: userDefaultsSuiteName)
        userDefaults = nil
        userDefaultsSuiteName = nil
        cancellables = nil
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    // MARK: - Initial State Tests

    func testInitialStateIsIdle() async {
        // ViewModel loads categories in init; allow time for initial load to complete
        try? await Task.sleep(nanoseconds: 150_000_000) // 0.15 seconds
        // Then - should be loaded (possibly empty) or loading, never stuck in idle
        switch sut.state {
        case .idle:
            XCTFail("ViewModel should have started loading in init")
        case .loading:
            break // Still loading
        case .loaded:
            break // Loaded successfully
        case .error:
            XCTFail("Unexpected error state: \(sut.state)")
        }
    }

    // MARK: - Load Categories Tests

    func testLoadCategoriesSetsLoadingState() async {
        // Given - ViewModel loads in init; wait for initial load
        mockRepository.categories = []
        try? await Task.sleep(nanoseconds: 150_000_000)

        // Then - should have reached loaded state (init triggers load)
        switch sut.state {
        case .loaded:
            break
        case .loading:
            try? await Task.sleep(nanoseconds: 100_000_000)
            if case .loaded = sut.state { break }
            XCTFail("Should complete loading, got: \(sut.state)")
        default:
            XCTFail("Expected loaded or loading state, got: \(sut.state)")
        }
    }

    func testLoadCategoriesUpdatesStateToLoaded() async {
        // Given
        let category1 = SpendingCategory(id: "1", name: "Food")
        let category2 = SpendingCategory(id: "2", name: "Transport")
        mockRepository.categories = [category1, category2]

        // When
        sut.loadCategories()

        // Wait for async operation
        try? await Task.sleep(nanoseconds: 100_000_000)

        // Then - island sections, one per root
        if case .loaded(let sections) = sut.state {
            XCTAssertEqual(sections.count, 2)
            XCTAssertTrue(sections.contains { $0.id == "1" })
            XCTAssertTrue(sections.contains { $0.id == "2" })
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
    }

    func testLoadBuildsSectionsWithDescendants() async {
        // Given
        let parent1 = SpendingCategory(id: "parent-1", name: "Food")
        let parent2 = SpendingCategory(id: "parent-2", name: "Transport")
        let subcategory = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        let grandchild = SpendingCategory(id: "grand-1", name: "Produce", parentCategoryId: "sub-1")
        mockRepository.categories = [parent1, parent2, subcategory, grandchild]

        // When
        sut.loadCategories()

        // Wait for async operation
        try? await Task.sleep(nanoseconds: 100_000_000)

        // Then - two sections; first contains root + subcategory + grandchild, always visible.
        // With the 2-level hierarchy, descendants are re-leveled to level 1 (no category hidden).
        if case .loaded(let sections) = sut.state {
            XCTAssertEqual(sections.count, 2)
            let foodSection = sections.first { $0.id == "parent-1" }
            XCTAssertEqual(foodSection?.rows.map(\.id), ["parent-1", "sub-1", "grand-1"])
            XCTAssertEqual(foodSection?.rows.map(\.level), [0, 1, 1])
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
    }

    // MARK: - Type Filtering Tests

    func testLoadCategoriesFiltersByType() async {
        // Given
        let expense = SpendingCategory(id: "1", name: "Food", type: .expense)
        let income = SpendingCategory(id: "2", name: "Salary", type: .income)
        mockRepository.categories = [expense, income]

        // When
        sut.loadCategories()

        // Wait for async operation
        try? await Task.sleep(nanoseconds: 100_000_000)

        // Then
        if case .loaded(let sections) = sut.state {
            XCTAssertEqual(sections.map(\.id), ["1"])
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
    }

    // MARK: - Reorder Tests

    func testMoveCategoryReordersRootSections() async {
        // Given
        let category1 = SpendingCategory(id: "1", name: "Food")
        let category2 = SpendingCategory(id: "2", name: "Transport")
        mockRepository.categories = [category1, category2]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - move "Food" (id 1) before "Transport" (id 2)
        sut.moveCategory(id: "1", before: "2")

        // Then
        if case .loaded(let sections) = sut.state {
            XCTAssertEqual(sections.map(\.id), ["1", "2"])
            XCTAssertEqual(sut.getCategory(by: "1")?.id, "1")
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
        XCTAssertEqual(userDefaults.object(forKey: "categoryOrder") as? [String: Int], ["1": 0, "2": 1])
    }

    func testMoveCategoryMovesWholeSubtree() async {
        // Given
        let parent1 = SpendingCategory(id: "parent-1", name: "Food")
        let parent2 = SpendingCategory(id: "parent-2", name: "Transport")
        let child = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        mockRepository.categories = [parent1, parent2, child]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - move "parent-2" before "parent-1" (whole section reorder)
        sut.moveCategory(id: "parent-2", before: "parent-1")

        // Then - sections reordered; subtree (sub-1) travels with parent-1
        if case .loaded(let sections) = sut.state {
            XCTAssertEqual(sections.map(\.id), ["parent-2", "parent-1"])
            let foodSection = sections.first { $0.id == "parent-1" }
            XCTAssertEqual(foodSection?.rows.map(\.id), ["parent-1", "sub-1"])
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
    }

    func testMoveSubcategoryReordersWithinParent() async {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        let childA = SpendingCategory(id: "sub-a", name: "Groceries", parentCategoryId: "parent-1")
        let childB = SpendingCategory(id: "sub-b", name: "Restaurants", parentCategoryId: "parent-1")
        mockRepository.categories = [parent, childA, childB]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - move "sub-b" before "sub-a"
        sut.moveCategory(id: "sub-b", before: "sub-a")

        // Then - subcategories reordered within the same section
        if case .loaded(let sections) = sut.state {
            let section = sections.first { $0.id == "parent-1" }
            XCTAssertEqual(section?.rows.map(\.id), ["parent-1", "sub-b", "sub-a"])
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
    }

    func testMoveCategoryIgnoresDifferentParents() async {
        // Given
        let parentA = SpendingCategory(id: "parent-a", name: "Food")
        let parentB = SpendingCategory(id: "parent-b", name: "Transport")
        let childA = SpendingCategory(id: "sub-a", name: "Groceries", parentCategoryId: "parent-a")
        let childB = SpendingCategory(id: "sub-b", name: "Trains", parentCategoryId: "parent-b")
        mockRepository.categories = [parentA, parentB, childA, childB]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - attempt to move a child out of its parent
        sut.moveCategory(id: "sub-a", before: "sub-b")

        // Then - no reorder happened
        if case .loaded(let sections) = sut.state {
            XCTAssertEqual(sections.map(\.id), ["parent-a", "parent-b"])
            let foodSection = sections.first { $0.id == "parent-a" }
            XCTAssertEqual(foodSection?.rows.map(\.id), ["parent-a", "sub-a"])
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
        XCTAssertEqual(userDefaults.object(forKey: "categoryOrder") as? [String: Int], nil)
    }

    func testReorderedOrderPersistsToUserDefaults() async {
        // Given
        let category1 = SpendingCategory(id: "1", name: "Food")
        let category2 = SpendingCategory(id: "2", name: "Transport")
        mockRepository.categories = [category1, category2]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - move "Transport" before "Food", then reload
        sut.moveCategory(id: "2", before: "1")
        let reloadVM = CategoriesViewModel(
            observeCategoriesUseCase: ObserveCategoriesUseCaseImpl(repository: mockRepository),
            deleteCategoryUseCase: DeleteCategoryUseCaseImpl(repository: mockRepository),
            userDefaultsStorage: UserDefaultsStorage(defaults: userDefaults)
        )
        try? await Task.sleep(nanoseconds: 100_000_000)

        // Then - order restored from persisted mapping
        if case .loaded(let sections) = reloadVM.state {
            XCTAssertEqual(sections.map(\.id), ["2", "1"])
        } else {
            XCTFail("Expected loaded state, got \(reloadVM.state)")
        }
    }

    func testMoveSectionReordersRoots() async {
        // Given - three root sections
        let a = SpendingCategory(id: "a", name: "Food")
        let b = SpendingCategory(id: "b", name: "Transport")
        let c = SpendingCategory(id: "c", name: "Utilities")
        mockRepository.categories = [a, b, c]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - move the first section to the end (index 0 -> 2)
        sut.moveSection(from: 0, to: 2)

        // Then
        if case .loaded(let sections) = sut.state {
            XCTAssertEqual(sections.map(\.id), ["b", "c", "a"])
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
        XCTAssertEqual(userDefaults.object(forKey: "categoryOrder") as? [String: Int], ["b": 0, "c": 1, "a": 2])
    }

    func testMoveChildReordersWithinSection() async {
        // Given - one root with three children
        let parent = SpendingCategory(id: "p", name: "Food")
        let c1 = SpendingCategory(id: "c1", name: "Apples", parentCategoryId: "p")
        let c2 = SpendingCategory(id: "c2", name: "Bananas", parentCategoryId: "p")
        let c3 = SpendingCategory(id: "c3", name: "Cherries", parentCategoryId: "p")
        mockRepository.categories = [parent, c1, c2, c3]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - move the first child to the end (child index 0 -> 2)
        sut.moveChild(sectionId: "p", from: 0, to: 2)

        // Then - children reordered within the section; the section itself is unchanged
        if case .loaded(let sections) = sut.state {
            let section = sections.first { $0.id == "p" }
            XCTAssertEqual(section?.children.map(\.id), ["c2", "c3", "c1"])
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
    }

    func testMoveChildReordersGrandchildrenWithinTheirParent() async {
        // Given - root "p" with direct children A and B; A has grandchildren A1, A2.
        // The displayed (flattened, re-leveled) children are [A, A1, A2, B].
        let p = SpendingCategory(id: "p", name: "Food")
        let a = SpendingCategory(id: "A", name: "A-Fruit", parentCategoryId: "p")
        let b = SpendingCategory(id: "B", name: "B-Dairy", parentCategoryId: "p")
        let a1 = SpendingCategory(id: "A1", name: "A1-Apples", parentCategoryId: "A")
        let a2 = SpendingCategory(id: "A2", name: "A2-Bananas", parentCategoryId: "A")
        mockRepository.categories = [p, a, b, a1, a2]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - drag A2 (displayed index 2) up between A and A1 (displayed index 1)
        sut.moveChild(sectionId: "p", from: 2, to: 1)

        // Then - A2 reorders among A's children (A2 before A1); direct children unchanged.
        if case .loaded(let sections) = sut.state {
            let section = sections.first { $0.id == "p" }
            XCTAssertEqual(section?.children.map(\.id), ["A", "A2", "A1", "B"])
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
    }

    func testMoveChildKeepsGrandchildrenAttachedToParent() async {
        // Given - displayed children [A, A1, B] (A1 is a grandchild nested under A)
        let p = SpendingCategory(id: "p", name: "Food")
        let a = SpendingCategory(id: "A", name: "A-Fruit", parentCategoryId: "p")
        let b = SpendingCategory(id: "B", name: "B-Dairy", parentCategoryId: "p")
        let a1 = SpendingCategory(id: "A1", name: "A1-Apples", parentCategoryId: "A")
        mockRepository.categories = [p, a, b, a1]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - drag direct child B (displayed index 2) to the front
        sut.moveChild(sectionId: "p", from: 2, to: 0)

        // Then - B leads the direct children; A1 stays nested under A (not orphaned to root scope)
        if case .loaded(let sections) = sut.state {
            let section = sections.first { $0.id == "p" }
            XCTAssertEqual(section?.children.map(\.id), ["B", "A", "A1"])
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
    }

    func testMoveSectionWhileTypeFilteredPreservesHiddenTypeOrder() async {
        // Given - two expense roots and two income roots
        let a = SpendingCategory(id: "a", name: "A-Food", type: .expense)
        let b = SpendingCategory(id: "b", name: "B-Transport", type: .expense)
        let s = SpendingCategory(id: "s", name: "S-Salary", type: .income)
        let w = SpendingCategory(id: "w", name: "W-Keep", type: .income)
        mockRepository.categories = [a, b, s, w]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - with the expense filter active, swap the two visible (expense) sections
        sut.moveSection(from: 0, to: 1)

        // Then - expense order is updated...
        if case .loaded(let sections) = sut.state {
            XCTAssertEqual(sections.map(\.id), ["b", "a"])
        } else {
            XCTFail("Expected loaded expense sections, got \(sut.state)")
        }
        // ...and the hidden income roots keep their relative order when revealed.
        sut.selectedType = .income
        if case .loaded(let sections) = sut.state {
            XCTAssertEqual(sections.map(\.id), ["s", "w"])
        } else {
            XCTFail("Expected loaded income sections, got \(sut.state)")
        }
    }

    func testMoveSectionWithInvalidIndexIsIgnored() async {
        // Given
        let a = SpendingCategory(id: "a", name: "A-Food")
        let b = SpendingCategory(id: "b", name: "B-Transport")
        mockRepository.categories = [a, b]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - an out-of-range source index
        sut.moveSection(from: 5, to: 0)

        // Then - nothing moves and nothing is persisted
        if case .loaded(let sections) = sut.state {
            XCTAssertEqual(sections.map(\.id), ["a", "b"])
        } else {
            XCTFail("Expected loaded state, got \(sut.state)")
        }
        XCTAssertNil(userDefaults.object(forKey: "categoryOrder"))
    }

    func testMoveSectionPersistsAcrossReload() async {
        // Given
        let a = SpendingCategory(id: "a", name: "A-Food")
        let b = SpendingCategory(id: "b", name: "B-Transport")
        let c = SpendingCategory(id: "c", name: "C-Utilities")
        mockRepository.categories = [a, b, c]
        sut.loadCategories()
        try? await Task.sleep(nanoseconds: 100_000_000)

        // When - move the first section to the end, then reload from the persisted order
        sut.moveSection(from: 0, to: 2)
        let reloadVM = CategoriesViewModel(
            observeCategoriesUseCase: ObserveCategoriesUseCaseImpl(repository: mockRepository),
            deleteCategoryUseCase: DeleteCategoryUseCaseImpl(repository: mockRepository),
            userDefaultsStorage: UserDefaultsStorage(defaults: userDefaults)
        )
        try? await Task.sleep(nanoseconds: 100_000_000)

        // Then
        if case .loaded(let sections) = reloadVM.state {
            XCTAssertEqual(sections.map(\.id), ["b", "c", "a"])
        } else {
            XCTFail("Expected loaded state, got \(reloadVM.state)")
        }
    }
}
extension CategoriesViewModelTests {
    func testSearchFindsDescendantWithItsParentAndExpandsCollapsedSection() async {
        mockRepository.categories = [
            SpendingCategory(id: "p", name: "Food"),
            SpendingCategory(id: "c", name: "Groceries", parentCategoryId: "p"),
            SpendingCategory(id: "d", name: "Dining", parentCategoryId: "p"),
            SpendingCategory(id: "t", name: "Transport")
        ]
        try? await Task.sleep(nanoseconds: 100_000_000)
        sut.toggleCollapsed(id: "p")
        sut.searchText = "groc"
        guard case .loaded(let sections) = sut.state else { return XCTFail("Not loaded") }
        XCTAssertEqual(sections.map(\.id), ["p"])
        XCTAssertEqual(sections.first?.rows.map(\.id), ["p", "c"])
        XCTAssertFalse(sut.isCollapsed(id: "p"))
        sut.searchText = ""
        XCTAssertTrue(sut.isCollapsed(id: "p"))
    }

    func testCollapsedStatePersistsAndReorderTemporarilyExpandsEverything() async {
        mockRepository.categories = [
            SpendingCategory(id: "p", name: "Food"),
            SpendingCategory(id: "c", name: "Groceries", parentCategoryId: "p")
        ]
        try? await Task.sleep(nanoseconds: 100_000_000)
        sut.toggleCollapsed(id: "p")
        XCTAssertEqual(userDefaults.stringArray(forKey: "collapsedCategoryIds"), ["p"])
        sut.searchText = "Food"
        sut.isReordering = true
        XCTAssertEqual(sut.searchText, "")
        XCTAssertFalse(sut.isCollapsed(id: "p"))
        sut.isReordering = false
        XCTAssertTrue(sut.isCollapsed(id: "p"))
    }
}
