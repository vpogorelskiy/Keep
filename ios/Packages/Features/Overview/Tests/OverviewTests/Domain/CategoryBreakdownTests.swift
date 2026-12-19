import CoreDomain
import XCTest
@testable import Overview

final class CategoryBreakdownTests: XCTestCase {
    func testUpToEightCategoriesEachGetTheirOwnSlice() {
        let sut = CategoryBreakdown(spendings: spendings([-80, -70, -60, -50, -40, -30, -20, -10]))

        XCTAssertEqual(sut.slices.count, 8)
        XCTAssertFalse(sut.slices.contains { $0.kind == .other })
        XCTAssertEqual(sut.slices.map(\.colorIndex), Array(0..<8))
        XCTAssertEqual(sut.rows.map(\.colorIndex), Array(0..<8))
    }

    func testCategoriesBeyondEightSlicesAreGroupedIntoOther() {
        let sut = CategoryBreakdown(spendings: spendings([-90, -80, -70, -60, -50, -40, -30, -20, -10]))

        XCTAssertEqual(sut.slices.count, 8, "At most 8 slices")
        XCTAssertEqual(sut.slices.last?.kind, .other)
        XCTAssertEqual(sut.slices.last?.magnitude, 30, "Other = the 8th and 9th categories (20 + 10)")
        XCTAssertNil(sut.slices.last?.colorIndex)
        XCTAssertEqual(sut.rows.count, 9, "Every category keeps its own row for drill-down")
        XCTAssertEqual(sut.rows.map(\.colorIndex), [0, 1, 2, 3, 4, 5, 6, nil, nil])
    }

    func testSliceMagnitudesAddUpToTheTotal() {
        let sut = CategoryBreakdown(spendings: spendings([-90, -80, -70, -60, -50, -40, -30, -20, -10, -5]))

        XCTAssertEqual(sut.slices.map(\.magnitude).reduce(0, +), 455)
        XCTAssertEqual(sut.total, -455)
    }

    func testPercentagesSumToHundred() {
        let samples: [[Amount]] = [
            [-1, -1, -1],
            [-642.30, -215, -120.50, -98.20, -50],
            [-90, -80, -70, -60, -50, -40, -30, -20, -10],
            [-1000, -1, -1, -1],
        ]
        for sample in samples {
            let percents = CategoryBreakdown(spendings: spendings(sample)).rows.map(\.percent)
            XCTAssertEqual(percents.reduce(0, +), 100, "\(sample)")
        }
    }

    func testPercentagesUseLargestRemainder() {
        // Exact shares are 33.33…% each; the leftover point goes to the first row.
        let sut = CategoryBreakdown(spendings: spendings([-1, -1, -1]))

        XCTAssertEqual(sut.rows.map(\.percent), [34, 33, 33])
    }

    func testMockupPercentages() {
        let sut = CategoryBreakdown(spendings: spendings([-642.30, -215, -120.50, -98.20, -50]))

        XCTAssertEqual(sut.rows.map(\.percent), [57, 19, 11, 9, 4])
        XCTAssertEqual(sut.rows.first?.share ?? 0, 642.30 / 1126, accuracy: 0.0001)
    }

    func testIncomeAmountsWork() {
        let sut = CategoryBreakdown(spendings: spendings([300, 100]))

        XCTAssertEqual(sut.rows.map(\.percent), [75, 25])
        XCTAssertEqual(sut.total, 400)
    }

    // MARK: - Selection

    func testSlicesCarryTheirShareAndPercent() {
        let sut = CategoryBreakdown(spendings: spendings([-75, -25]))

        XCTAssertEqual(sut.slices.map(\.percent), [75, 25])
        XCTAssertEqual(sut.slices[0].share, 0.75, accuracy: 0.0001)
        XCTAssertEqual(sut.slices[1].share, 0.25, accuracy: 0.0001)
    }

    func testOtherSliceAggregatesTheGroupedRowsShareAndPercent() throws {
        let sut = CategoryBreakdown(spendings: spendings([-90, -80, -70, -60, -50, -40, -30, -20, -10]))

        let other = try XCTUnwrap(sut.slice(id: CategoryBreakdown.Constants.otherSliceId))
        XCTAssertEqual(other.kind, .other)
        XCTAssertEqual(other.share, 30.0 / 450, accuracy: 0.0001)
        XCTAssertEqual(other.percent, sut.rows.suffix(2).map(\.percent).reduce(0, +), "Matches the grouped rows in the list")
        XCTAssertEqual(sut.slices.map(\.percent).reduce(0, +), 100)
    }

    func testSliceLookupByCategoryId() {
        let sut = CategoryBreakdown(spendings: spendings([-30, -10]))

        XCTAssertEqual(sut.slice(id: "c1")?.kind, .category(id: "c1"))
        XCTAssertNil(sut.slice(id: "missing"))
        XCTAssertNil(sut.slice(id: CategoryBreakdown.Constants.otherSliceId), "No Other slice without grouping")
    }

    func testZeroTotalGivesZeroShares() {
        let sut = CategoryBreakdown(spendings: spendings([0, 0]))

        XCTAssertEqual(sut.slices.map(\.share), [0, 0])
        XCTAssertEqual(sut.slices.map(\.percent), [0, 0])
    }

    func testSelectingACategoryMovesItsRowToTheTop() throws {
        let sut = CategoryBreakdown(spendings: spendings([-40, -30, -20, -10]))

        let slice = try XCTUnwrap(sut.slice(id: "c2"))
        XCTAssertEqual(sut.sliceRows(slice).map(\.id), ["c2"])
        XCTAssertEqual(sut.orderedRows(selecting: slice).map(\.id), ["c2", "c0", "c1", "c3"])
        XCTAssertEqual(sut.orderedRows(selecting: nil).map(\.id), ["c0", "c1", "c2", "c3"], "No selection: original order")
    }

    func testSelectingOtherMovesAllGroupedRowsToTheTopInOrder() throws {
        let sut = CategoryBreakdown(spendings: spendings([-90, -80, -70, -60, -50, -40, -30, -20, -10]))

        let other = try XCTUnwrap(sut.slice(id: CategoryBreakdown.Constants.otherSliceId))
        XCTAssertEqual(sut.sliceRows(other).map(\.id), ["c7", "c8"])
        XCTAssertEqual(sut.orderedRows(selecting: other).map(\.id), ["c7", "c8", "c0", "c1", "c2", "c3", "c4", "c5", "c6"])
    }

    func testEmptyBreakdown() {
        let sut = CategoryBreakdown(spendings: [])

        XCTAssertTrue(sut.rows.isEmpty)
        XCTAssertTrue(sut.slices.isEmpty)
        XCTAssertEqual(sut.total, .zero)
    }
}

// MARK: - Private Methods

private extension CategoryBreakdownTests {
    func spendings(_ amounts: [Amount]) -> [CategorySpending] {
        amounts.enumerated().map { index, amount in
            CategorySpending(
                category: SpendingCategory(id: "c\(index)", name: "Category \(index)", parentCategoryId: nil),
                amount: amount
            )
        }
    }
}
