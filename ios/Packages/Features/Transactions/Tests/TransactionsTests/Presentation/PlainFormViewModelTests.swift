import CoreDomain
import TagsApi
import TestSupport
import XCTest
@testable import Transactions

/// The plain form where the sheet's older tests don't reach: failed saves other than a new transaction,
/// a save in progress, lookups that fail and an account deleted meanwhile.
@MainActor
final class PlainFormViewModelTests: XCTestCase {
    // MARK: - Public Methods

    func testFailedEdit_ShowsTheError_AndRecordsNothing() async {
        let deps = StubFormDeps()
        deps.updateTransaction.error = TestError.failed
        deps.getTransactions.transactionsToReturn = [transaction(id: "tx")]
        let sut = await loadedSut(deps, mode: .edit(transactionId: "tx"))

        let isSaved = await sut.save()

        assertNotSaved(isSaved, sut, deps)
    }

    func testFailedDraftConfirmation_ShowsTheError_AndRecordsNothing() async {
        let deps = StubFormDeps()
        deps.drafts.drafts = [transaction(id: "draft")]
        deps.drafts.confirmError = TestError.failed
        let sut = await loadedSut(deps, mode: .editDraft(draftId: "draft"))

        let isSaved = await sut.save()

        assertNotSaved(isSaved, sut, deps)
    }

    func testSaveIsOffWhileSaving() async {
        let gate = SaveGate()
        var deps = StubFormDeps()
        deps.createTransactionUseCase = GatedCreateTransactionUseCase(gate: gate)
        let sut = await loadedSut(deps)
        sut.plain.setFromAmount("5")
        XCTAssertTrue(sut.canSave)

        let saving = Task { await sut.save() }
        await waitUntil { gate.isHolding }

        XCTAssertFalse(sut.canSave, "A second tap would save the transaction twice")
        gate.open()
        let isSaved = await saving.value
        XCTAssertTrue(isSaved)
    }

    func testFailedLookups_LeaveTheFormUsable() async {
        var deps = StubFormDeps()
        deps.currencies.error = TestError.failed
        deps.saveFavorite.error = TestError.failed
        deps.getTagsUseCase = FailingGetTagsUseCase()

        let sut = await loadedSut(deps)
        sut.plain.setFromAmount("5")
        let isSaved = await sut.save()

        XCTAssertTrue(isSaved)
        XCTAssertEqual(deps.createTransaction.createdTransactions.count, 1)
        XCTAssertNil(sut.form.error)
    }

    func testDeletedToAccount_FallsBackToTheFromAccount() async {
        let deps = StubFormDeps()
        let sut = await loadedSut(deps)
        sut.plain.setType(.transfer)
        sut.plain.selectToAccount(accountId: "card")
        sut.plain.setFromAmount("10")

        deps.accounts.send([StubFormDeps.cash])
        await waitUntil { sut.details.accounts.count == 1 }

        guard case .transfer(_, let to, _) = sut.plain.state.amountType else { return XCTFail("Expected a transfer") }
        XCTAssertEqual(to.currency, "USD")
        XCTAssertEqual(to.value, "10")
    }
}

// MARK: - Private Methods

private extension PlainFormViewModelTests {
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
        Transaction(id: id, type: .expense, fromAmount: 5, fromAccountId: "card", tags: ["trip"])
    }

    func assertNotSaved(
        _ isSaved: Bool,
        _ sut: AddTransactionSheetViewModel,
        _ deps: StubFormDeps,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertFalse(isSaved, file: file, line: line)
        XCTAssertEqual(sut.form.error, "Test failure", file: file, line: line)
        XCTAssertTrue(sut.canSave, "The form stays open to try again", file: file, line: line)
        XCTAssertEqual(deps.recordTagUsage.recorded, [], file: file, line: line)
        XCTAssertNil(deps.userDefaults.lastUsedAccountId, file: file, line: line)
    }
}

// MARK: - Doubles

private enum TestError: LocalizedError {
    case failed

    var errorDescription: String? { "Test failure" }
}

private struct FailingGetTagsUseCase: GetTagsUseCase {
    func execute() async throws -> [TagUsage] { throw TestError.failed }
}
