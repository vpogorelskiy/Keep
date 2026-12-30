import CoreDomain
import HelpApi
import TestSupport
import XCTest
@testable import Transactions

/// What the Add Transaction sheet reports to the voice and split tips (ADR 0062): new
/// transactions count, edits and failed saves don't, and a saved split retires the split tip.
@MainActor
final class AddTransactionFeatureTipEventsTests: XCTestCase {
    // MARK: - Public Methods

    func testNewTransaction_ReportsASave() async {
        let deps = StubFormDeps()
        let sut = await loadedSut(deps)
        sut.plain.setFromAmount("5")

        let isSaved = await sut.save()

        XCTAssertTrue(isSaved)
        XCTAssertEqual(deps.featureTipEventReporter.events, [.transactionSaved])
    }

    func testCopy_ReportsASave() async {
        let deps = StubFormDeps()
        deps.getTransactions.transactionsToReturn = [transaction(id: "tx")]
        let sut = await loadedSut(deps, mode: .copy(transactionId: "tx"))

        let isSaved = await sut.save()

        XCTAssertTrue(isSaved)
        XCTAssertEqual(deps.featureTipEventReporter.events, [.transactionSaved], "A copy is a new transaction")
    }

    func testEdit_ReportsNothing() async {
        let deps = StubFormDeps()
        deps.getTransactions.transactionsToReturn = [transaction(id: "tx")]
        let sut = await loadedSut(deps, mode: .edit(transactionId: "tx"))

        let isSaved = await sut.save()

        XCTAssertTrue(isSaved)
        XCTAssertEqual(deps.featureTipEventReporter.events, [], "Editing adds no transaction")
    }

    func testFailedSave_ReportsNothing() async {
        let deps = StubFormDeps()
        deps.createTransaction.error = TestError.failed
        let sut = await loadedSut(deps)
        sut.plain.setFromAmount("5")

        let isSaved = await sut.save()

        XCTAssertFalse(isSaved)
        XCTAssertEqual(deps.featureTipEventReporter.events, [])
    }

    func testNewSplit_ReportsASaveAndTheSplit() async {
        let deps = StubFormDeps()
        let sut = await loadedSut(deps)
        sut.plain.setFromAmount("12")
        sut.beginSplit()
        sut.split?.assignRemaining()
        sut.split?.selectCategory("food")

        let isSaved = await sut.save()

        XCTAssertTrue(isSaved)
        XCTAssertEqual(deps.featureTipEventReporter.events, [.transactionSaved, .splitSaved])
    }

    func testAbandonedSplit_ReportsOnlyThePlainSave() async {
        let deps = StubFormDeps()
        let sut = await loadedSut(deps)
        sut.plain.setFromAmount("5")
        sut.plain.setCategory(categoryId: "food")
        sut.beginSplit()
        sut.split?.cancelInput()
        XCTAssertNil(sut.split, "The first input was cancelled")

        let isSaved = await sut.save()

        XCTAssertTrue(isSaved)
        XCTAssertEqual(deps.featureTipEventReporter.events, [.transactionSaved], "No split was saved")
    }
}

// MARK: - Private Methods

private extension AddTransactionFeatureTipEventsTests {
    func loadedSut(
        _ deps: StubFormDeps,
        mode: AddTransactionSheetViewModel.Mode = .create()
    ) async -> AddTransactionSheetViewModel {
        let sut = AddTransactionSheetViewModel(deps: deps, mode: mode)
        start(sut)
        await waitUntil { !sut.isLoading }
        return sut
    }

    func transaction(id: String) -> Transaction {
        Transaction(id: id, type: .expense, fromAmount: 5, fromAccountId: "card")
    }
}

// MARK: - Doubles

private enum TestError: Error {
    case failed
}
