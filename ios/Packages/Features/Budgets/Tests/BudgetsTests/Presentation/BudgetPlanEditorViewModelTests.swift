@testable import Budgets
import CoreDomain
import CoreUI
import CurrenciesApi
import TestSupport
import XCTest

@MainActor
final class BudgetPlanEditorViewModelTests: XCTestCase {
    func testNewPlanNeedsIncomeAndSavesAllLines() async {
        let repository = MockBudgetLineRepository()
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository, categories: [food]))
        await sut.load()
        XCTAssertFalse(sut.canSave)
        type("4200", into: BudgetLine.incomeId, sut)
        sut.addCategories(["food"])
        await waitUntil { sut.categoryLines.count == 1 }
        type("300", into: "food", sut)
        type("700", into: BudgetLine.otherId, sut)
        XCTAssertEqual(sut.savings, 3200)
        XCTAssertTrue(sut.canSave)

        await sut.save()

        XCTAssertTrue(sut.isFinished)
        XCTAssertEqual(Set(repository.lines.map(\.id)), ["income", "food", "other"])
        XCTAssertEqual(repository.lines.first { $0.id == "food" }?.amount, 300)
    }

    func testOverPlannedIsAllowed() async {
        let repository = MockBudgetLineRepository()
        repository.lines = [BudgetLine.income(amount: 100, currencyCode: "USD"), BudgetLine.other(amount: 150, currencyCode: "USD")]
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository))
        await sut.load()
        XCTAssertTrue(sut.isOverPlanned)
        XCTAssertEqual(sut.savings, -50)
        XCTAssertTrue(sut.canSave)
        XCTAssertEqual(sut.barShares.rest, 50.0 / 150.0, accuracy: 0.0001)
        assertSharesFillTheBar(sut.barShares)
    }

    func testCategoriesAloneOverTheIncome_FillTheIncomeThenShowTheExcess() async {
        let repository = MockBudgetLineRepository()
        repository.lines = [
            BudgetLine.income(amount: 20_000, currencyCode: "USD"),
            BudgetLine.category("food", amount: 20_000, currencyCode: "USD"),
            BudgetLine.category("rent", amount: 15_000, currencyCode: "USD"),
            BudgetLine.other(amount: 0, currencyCode: "USD")
        ]
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository, categories: [food, rent]))
        await sut.load()

        let shares = sut.barShares

        XCTAssertEqual(shares.categories, 20_000.0 / 35_000.0, accuracy: 0.0001, "the categories fill the income")
        XCTAssertEqual(shares.other, 0)
        XCTAssertEqual(shares.rest, 15_000.0 / 35_000.0, accuracy: 0.0001, "the rest is over the income")
        assertSharesFillTheBar(shares)
    }

    func testUnchangedLineInAnotherCurrencyKeepsItsCurrency() async {
        let repository = MockBudgetLineRepository()
        let eurLine = BudgetLine.category("food", amount: 100, currencyCode: "EUR")
        repository.lines = [BudgetLine.income(amount: 1000, currencyCode: "USD"), eurLine]
        let deps = TestEditorDeps(
            repository: repository,
            categories: [food],
            currencies: [
                Currency(id: "USD", name: "Dollar", symbol: "$", country: "US", exchangeRate: 1),
                Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.5)
            ]
        )
        let sut = BudgetPlanEditorViewModel(deps: deps)
        await sut.load()
        XCTAssertEqual(sut.categoryLines.first?.amount, 200)
        type("500", into: BudgetLine.otherId, sut)

        await sut.save()

        XCTAssertEqual(repository.lines.first { $0.id == "food" }, eurLine)
        XCTAssertEqual(repository.lines.first { $0.id == "other" }?.currencyCode, "USD")
    }

    func testRemoveLineAndDeletePlan() async {
        let repository = MockBudgetLineRepository()
        repository.lines = [BudgetLine.income(amount: 1000, currencyCode: "USD"), BudgetLine.category("food", amount: 100, currencyCode: "USD")]
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository, categories: [food]))
        await sut.load()
        sut.removeLine(id: "food")
        await sut.save()
        XCTAssertNil(repository.lines.first { $0.id == "food" })

        await sut.deletePlan()
        XCTAssertTrue(repository.lines.isEmpty)
    }

    func testRemoveLineUpdatesTotalsAndIsLeftOutOfTheSavedPlan() async {
        let repository = MockBudgetLineRepository()
        let rentLine = BudgetLine.category("rent", amount: 200, currencyCode: "USD")
        let otherLine = BudgetLine.other(amount: 50, currencyCode: "USD")
        repository.lines = [
            BudgetLine.income(amount: 1000, currencyCode: "USD"),
            BudgetLine.category("food", amount: 100, currencyCode: "USD"),
            rentLine,
            otherLine
        ]
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository, categories: [food, rent]))
        await sut.load()
        XCTAssertEqual(sut.plannedSpending, 350)
        XCTAssertEqual(sut.savings, 650)

        sut.removeLine(id: "food")

        XCTAssertEqual(sut.plannedSpending, 250)
        XCTAssertEqual(sut.savings, 750)
        XCTAssertFalse(sut.categoryIdsInPlan.contains("food"))
        XCTAssertEqual(sut.barShares.categories, 0.2, accuracy: 0.0001)
        XCTAssertEqual(sut.barShares.other, 0.05, accuracy: 0.0001)
        XCTAssertEqual(sut.barShares.rest, 0.75, accuracy: 0.0001)
        assertSharesFillTheBar(sut.barShares)

        await sut.save()

        XCTAssertEqual(repository.saveCalls.last?.deletedIds, ["food"])
        XCTAssertEqual(repository.saveCalls.last?.upserts.isEmpty, true)
        XCTAssertEqual(Set(repository.lines.map(\.id)), ["income", "rent", "other"])
        XCTAssertEqual(repository.lines.first { $0.id == "rent" }, rentLine)
        XCTAssertEqual(repository.lines.first { $0.id == "other" }, otherLine)

        sut.addCategories(["food"])
        await waitUntil { sut.categoryLines.first { $0.id == "food" }?.amount == .zero }
        XCTAssertTrue(sut.categoryIdsInPlan.contains("food"))
    }

    func testRemovingTheEditedLineClosesTheAmountSheet() async {
        let repository = MockBudgetLineRepository()
        repository.lines = [
            BudgetLine.income(amount: 1000, currencyCode: "USD"),
            BudgetLine.category("food", amount: 100, currencyCode: "USD")
        ]
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository, categories: [food]))
        await sut.load()
        sut.beginEditing(lineId: "food")
        XCTAssertEqual(sut.amountInput?.lineId, "food")

        sut.removeLine(id: "food")

        XCTAssertNil(sut.amountInput)
    }

    func testRemovingALineKeepsLinesOfDeletedCategories() async {
        let repository = MockBudgetLineRepository()
        let orphan = BudgetLine.category("gone", amount: 80, currencyCode: "USD")
        repository.lines = [
            BudgetLine.income(amount: 1000, currencyCode: "USD"),
            BudgetLine.category("food", amount: 100, currencyCode: "USD"),
            orphan
        ]
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository, categories: [food]))
        await sut.load()
        sut.removeLine(id: "food")

        await sut.save()

        XCTAssertEqual(repository.saveCalls.last?.deletedIds, ["food"])
        XCTAssertFalse(repository.saveCalls.last?.deletedIds.contains("gone") ?? true)
        XCTAssertEqual(repository.lines.first { $0.id == "gone" }, orphan)
    }

    func testSaveFailureShowsErrorAndKeepsEditorOpen() async {
        let repository = MockBudgetLineRepository()
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository))
        await sut.load()
        type("100", into: BudgetLine.incomeId, sut)
        repository.saveError = NSError(domain: "test", code: 1)
        await sut.save()
        XCTAssertFalse(sut.isFinished)
        XCTAssertNotNil(sut.errorMessage)
    }

    func testLoadFailureKeepsTheEditorReadOnlyAndIsTracked() async {
        let repository = MockBudgetLineRepository()
        repository.lines = [BudgetLine.income(amount: 1000, currencyCode: "USD")]
        repository.getError = NSError(domain: "test", code: 1)
        let analytics = SpyAnalyticsService()
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository, analytics: analytics))
        await sut.load()

        type("500", into: BudgetLine.incomeId, sut)

        XCTAssertFalse(sut.isLoaded)
        XCTAssertNil(sut.amountInput)
        XCTAssertFalse(sut.canSave)
        XCTAssertEqual(analytics.errorEvents.count, 1)
        await sut.save()
        XCTAssertTrue(repository.saveCalls.isEmpty)
    }

    func testCancelledLoadTracksNothingAndTheNextLoadFillsTheEditor() async {
        let repository = MockBudgetLineRepository()
        repository.lines = [BudgetLine.income(amount: 1000, currencyCode: "USD")]
        repository.getError = CancellationError()
        let analytics = SpyAnalyticsService()
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository, analytics: analytics))
        await sut.load()
        XCTAssertFalse(sut.isLoaded)
        XCTAssertTrue(analytics.events.isEmpty)

        repository.getError = nil
        await sut.load()

        XCTAssertTrue(sut.isLoaded)
        XCTAssertFalse(sut.income.amount.isZero)
    }

    func testLineOfDeletedCategoryIsHiddenButKeptOnSave() async {
        let repository = MockBudgetLineRepository()
        let orphan = BudgetLine.category("gone", amount: 80, currencyCode: "USD")
        repository.lines = [BudgetLine.income(amount: 1000, currencyCode: "USD"), orphan]
        let sut = BudgetPlanEditorViewModel(deps: TestEditorDeps(repository: repository, categories: [food]))
        await sut.load()
        XCTAssertTrue(sut.categoryLines.isEmpty)
        type("200", into: BudgetLine.otherId, sut)

        await sut.save()

        XCTAssertEqual(repository.lines.first { $0.id == "gone" }, orphan)
        XCTAssertFalse(repository.saveCalls.last?.deletedIds.contains("gone") ?? true)
    }

    func testConfirmingAnUnchangedAmountKeepsTheStoredLine() async {
        let repository = MockBudgetLineRepository()
        let eurLine = BudgetLine.category("food", amount: 100, currencyCode: "EUR")
        repository.lines = [BudgetLine.income(amount: 1000, currencyCode: "USD"), eurLine]
        let deps = TestEditorDeps(
            repository: repository,
            categories: [food],
            currencies: [
                Currency(id: "USD", name: "Dollar", symbol: "$", country: "US", exchangeRate: 1),
                Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.5)
            ]
        )
        let sut = BudgetPlanEditorViewModel(deps: deps)
        await sut.load()
        sut.beginEditing(lineId: "food")
        sut.confirmAmount()
        type("50", into: BudgetLine.otherId, sut)

        await sut.save()

        XCTAssertEqual(repository.lines.first { $0.id == "food" }, eurLine)
        XCTAssertFalse(repository.saveCalls.last?.upserts.contains { $0.id == "food" } ?? true)
    }
}

// MARK: - Private Methods

private extension BudgetPlanEditorViewModelTests {
    var food: SpendingCategory { SpendingCategory(id: "food", name: "Food", type: .expense) }
    var rent: SpendingCategory { SpendingCategory(id: "rent", name: "Rent", type: .expense) }

    func assertSharesFillTheBar(
        _ shares: BudgetPlanEditorViewModel.BarShares,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(shares.categories + shares.other + shares.rest, 1, accuracy: 0.0001, "the segments never overflow the bar", file: file, line: line)
    }

    func type(
        _ digits: String,
        into lineId: String,
        _ sut: BudgetPlanEditorViewModel
    ) {
        sut.beginEditing(lineId: lineId)
        for digit in digits.compactMap({ Int(String($0)) }) {
            sut.pressKey(.digit(digit))
        }
        sut.confirmAmount()
    }
}
