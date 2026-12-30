@testable import Budgets
import CoreDomain
import XCTest

final class SaveBudgetPlanUseCaseTests: XCTestCase {
    func testWritesOnlyChangedLinesAndDeletesRemovedOnes() async throws {
        let repository = MockBudgetLineRepository()
        let income = BudgetLine.income(amount: 4200, currencyCode: "USD")
        let food = BudgetLine.category("food", amount: 300, currencyCode: "USD")
        let rent = BudgetLine.category("rent", amount: 1200, currencyCode: "USD")
        repository.lines = [income, food, rent]
        var editedFood = food
        editedFood.amount = 350
        let other = BudgetLine.other(amount: 700, currencyCode: "USD")

        try await SaveBudgetPlanUseCaseImpl(repository: repository).execute(lines: [income, editedFood, other], previous: [income, food, rent])

        XCTAssertEqual(repository.saveCalls.count, 1)
        XCTAssertEqual(Set(repository.saveCalls[0].upserts.map(\.id)), ["food", BudgetLine.otherId])
        XCTAssertEqual(repository.saveCalls[0].deletedIds, ["rent"])
    }

    func testNoChangesWritesNothing() async throws {
        let repository = MockBudgetLineRepository()
        let lines = [BudgetLine.income(amount: 1, currencyCode: "USD")]
        try await SaveBudgetPlanUseCaseImpl(repository: repository).execute(lines: lines, previous: lines)
        XCTAssertTrue(repository.saveCalls.isEmpty)
    }

    func testDeterministicIds() {
        XCTAssertEqual(BudgetLine.income(amount: 1, currencyCode: "USD").id, "income")
        XCTAssertEqual(BudgetLine.other(amount: 1, currencyCode: "USD").id, "other")
        XCTAssertEqual(BudgetLine.category("food", amount: 1, currencyCode: "USD").id, "food")
    }
}
