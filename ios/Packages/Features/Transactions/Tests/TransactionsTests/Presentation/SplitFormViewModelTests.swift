import CoreDomain
import FactoryKit
import TestSupport
import XCTest
@testable import Transactions

/// The split form where the sheet's older tests don't reach: a save in progress, and the date picked in
/// the header while splitting.
@MainActor
final class SplitFormViewModelTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() async throws {
        _ = StubFormDeps.registerContainer()
    }

    override func tearDown() async throws {
        Container.shared.reset()
    }

    func testSaveIsOffWhileSaving() async {
        let gate = SaveGate()
        Container.shared.saveGroupTransactionUseCase.register { GatedSaveGroupTransactionUseCase(gate: gate) }
        let sut = await assignedSplit()
        XCTAssertTrue(sut.canSave)

        let saving = Task { await sut.save() }
        await waitUntil { gate.isHolding }

        XCTAssertFalse(sut.canSave, "A second tap would save the split twice")
        gate.open()
        let isSaved = await saving.value
        XCTAssertTrue(isSaved)
    }

    func testSavesTheDatePickedWhileSplitting() async throws {
        let saveGroup = MockSaveGroupTransactionUseCase()
        Container.shared.saveGroupTransactionUseCase.register { saveGroup }
        let sut = await assignedSplit()
        let date = Date(timeIntervalSince1970: 1_000_000)

        sut.setDate(date)
        _ = await sut.save()

        let call = try XCTUnwrap(saveGroup.calls.first)
        XCTAssertEqual(call.parts.map(\.date), [date])
    }
}

// MARK: - Private Methods

private extension SplitFormViewModelTests {
    /// The sheet with a split of 12 that is fully assigned to Food.
    func assignedSplit() async -> AddTransactionSheetViewModel {
        let sut = AddTransactionSheetViewModel(deps: StubFormDeps())
        await waitUntil { !sut.isLoading }
        sut.plain.setFromAmount("12")
        sut.beginSplit()
        sut.split?.assignRemaining()
        sut.split?.selectCategory("food")
        return sut
    }
}
