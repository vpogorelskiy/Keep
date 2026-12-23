@testable import Budgets
import CategoriesApi
import CoreDomain
import XCTest

@MainActor
final class BudgetCategoryPickerViewModelTests: XCTestCase {
    func testListsExpenseCategoriesNotInThePlan() async {
        let sut = BudgetCategoryPickerViewModel(
            getTopLevelCategoriesUseCase: StubTopLevelCategories(categories: [
                SpendingCategory(id: "food", name: "Food", type: .expense),
                SpendingCategory(id: "rent", name: "Rent", type: .expense),
                SpendingCategory(id: "salary", name: "Salary", type: .income)
            ]),
            analytics: SilentAnalytics(),
            excludedCategoryIds: ["rent"]
        )
        await sut.load()
        XCTAssertEqual(sut.categories.map(\.id), ["food"])
    }

    func testToggleKeepsTheTapOrder() {
        let sut = BudgetCategoryPickerViewModel(
            getTopLevelCategoriesUseCase: StubTopLevelCategories(categories: []),
            analytics: SilentAnalytics(),
            excludedCategoryIds: []
        )
        sut.toggle("b")
        sut.toggle("a")
        sut.toggle("c")
        sut.toggle("a")
        XCTAssertEqual(sut.selectedIds, ["b", "c"])
    }

    func testLoadFailureIsTrackedAndShowsAnEmptyList() async {
        let analytics = SpyAnalyticsService()
        let sut = BudgetCategoryPickerViewModel(
            getTopLevelCategoriesUseCase: StubTopLevelCategories(categories: [], error: NSError(domain: "test", code: 1)),
            analytics: analytics,
            excludedCategoryIds: []
        )
        await sut.load()
        XCTAssertTrue(sut.isLoaded)
        XCTAssertTrue(sut.categories.isEmpty)
        XCTAssertEqual(analytics.errorEvents.count, 1)
    }

    func testCancelledLoadTracksNothingAndTheNextOneLoads() async {
        let analytics = SpyAnalyticsService()
        let sut = BudgetCategoryPickerViewModel(
            getTopLevelCategoriesUseCase: StubTopLevelCategories(categories: [], error: CancellationError()),
            analytics: analytics,
            excludedCategoryIds: []
        )
        await sut.load()
        XCTAssertFalse(sut.isLoaded, "Leaving the picker isn't a failed load")
        XCTAssertTrue(analytics.events.isEmpty)

        let again = BudgetCategoryPickerViewModel(
            getTopLevelCategoriesUseCase: StubTopLevelCategories(categories: [SpendingCategory(id: "food", name: "Food", type: .expense)]),
            analytics: analytics,
            excludedCategoryIds: []
        )
        await again.load()
        XCTAssertTrue(again.isLoaded)
    }
}

// MARK: - Mocks

private struct StubTopLevelCategories: GetTopLevelCategoriesUseCase {
    let categories: [SpendingCategory]
    var error: Error?

    func execute() async throws -> [SpendingCategory] {
        if let error { throw error }
        return categories
    }
}
