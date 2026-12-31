@testable import Categories
import CoreDomain
import CoreUtilities
import Foundation
import TestSupport
import XCTest

/// Picker mode as used by the deletion sheet: same-type categories, minus the excluded subtree.
@MainActor
final class CategoriesViewModelSelectionTests: XCTestCase {
    // MARK: - Public Methods

    func testExcludedRootHidesItsWholeSubtree() async {
        let sections = await loadedSections(excluding: ["housing"])

        XCTAssertEqual(sections.map(\.id), ["food"])
        XCTAssertEqual(sections.first?.children.map(\.id), ["groceries"])
    }

    func testExcludedSubcategoryKeepsItsParentAndSiblings() async {
        let sections = await loadedSections(excluding: ["rent"])

        XCTAssertEqual(sections.map(\.id), ["food", "housing"])
        XCTAssertEqual(sections.first { $0.id == "housing" }?.children.map(\.id), ["utilities"])
    }

    func testExclusionKeepsTheTypeFilter() async {
        let sections = await loadedSections(excluding: [])

        XCTAssertFalse(sections.contains { $0.id == "salary" })
    }

    func testDefaultSelectionModeHidesNothing() async {
        let viewModel = makeViewModel(mode: .selection(filter: nil, newCategoryShortcutType: .expense))

        let sections = await waitForSections(of: viewModel)

        XCTAssertEqual(Set(sections.map(\.id)), ["food", "housing", "salary"])
    }

    // MARK: - Private Variables

    private let repository = MockCategoryRepository()
    private let defaults = Foundation.UserDefaults(suiteName: "CategoriesViewModelSelectionTests-\(UUID().uuidString)") ?? .standard
}

// MARK: - Private Methods

private extension CategoriesViewModelSelectionTests {
    func loadedSections(excluding ids: Set<String>) async -> [CategorySectionViewModel] {
        let viewModel = makeViewModel(
            mode: .selection(filter: .expense, newCategoryShortcutType: .expense, excludedIds: ids)
        )
        return await waitForSections(of: viewModel)
    }

    func makeViewModel(mode: CategoriesListDisplayMode) -> CategoriesViewModel {
        repository.categories = [
            SpendingCategory(id: "food", name: "Food", type: .expense),
            SpendingCategory(id: "groceries", name: "Groceries", parentCategoryId: "food", type: .expense),
            SpendingCategory(id: "housing", name: "Housing", type: .expense),
            SpendingCategory(id: "rent", name: "Rent", parentCategoryId: "housing", type: .expense),
            SpendingCategory(id: "utilities", name: "Utilities", parentCategoryId: "housing", type: .expense),
            SpendingCategory(id: "salary", name: "Salary", type: .income)
        ]
        return CategoriesViewModel(
            observeCategoriesUseCase: ObserveCategoriesUseCaseImpl(repository: repository),
            deleteCategoryUseCase: DeleteCategoryUseCaseImpl(repository: repository),
            userDefaultsStorage: UserDefaultsStorage(defaults: defaults),
            displayMode: mode
        )
    }

    func waitForSections(of viewModel: CategoriesViewModel) async -> [CategorySectionViewModel] {
        // The screen's `.task`, which loads and follows the categories.
        let following = Task { await viewModel.start() }
        defer { following.cancel() }
        await waitUntil {
            if case .loaded(let sections) = viewModel.state, !sections.isEmpty { return true }
            return false
        }
        if case .loaded(let sections) = viewModel.state {
            return sections
        }
        XCTFail("sections never loaded")
        return []
    }
}
