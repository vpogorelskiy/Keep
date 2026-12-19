@testable import Categories
import Combine
import CoreDomain
import CoreUtilities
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

    private var cancellables = Set<AnyCancellable>()
    private let repository = MockCategoryRepository()
    private let defaults = UserDefaults(suiteName: "CategoriesViewModelSelectionTests-\(UUID().uuidString)") ?? .standard

    // MARK: - Constants

    private enum Constants {
        static let timeout: TimeInterval = 2
    }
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
        let loaded = expectation(description: "sections loaded")
        var result: [CategorySectionViewModel] = []
        viewModel.$state
            .compactMap { state -> [CategorySectionViewModel]? in
                if case .loaded(let sections) = state, !sections.isEmpty { return sections }
                return nil
            }
            .first()
            .sink { sections in
                result = sections
                loaded.fulfill()
            }
            .store(in: &cancellables)
        viewModel.loadCategories()
        await fulfillment(of: [loaded], timeout: Constants.timeout)
        return result
    }
}
