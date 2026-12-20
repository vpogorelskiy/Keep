import Combine
import CoreDomain
import FactoryKit
import TestSupport
import XCTest
@testable import Transactions

/// The sheet's view model as coordinator: which form is shown, and that the sheet hears about
/// changes inside the forms. SwiftUI doesn't observe an `ObservableObject` held by another one.
@MainActor
final class AddTransactionCoordinatorTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() async throws {
        _ = StubFormDeps.registerContainer()
    }

    override func tearDown() async throws {
        Container.shared.reset()
    }

    func testAChangeInThePlainForm_UpdatesTheSheet() async {
        let sut = await loadedSut()

        XCTAssertTrue(publishes(sut) { sut.plain.setFromAmount("12") })
        XCTAssertTrue(sut.canSave)
    }

    func testAChangeInTheSplitForm_UpdatesTheSheet() async {
        let sut = await loadedSut()
        sut.plain.setFromAmount("12")
        sut.beginSplit()

        XCTAssertTrue(publishes(sut) { sut.split?.assignRemaining() })
        XCTAssertEqual(sut.split?.state.input?.kind, .remainderCategory)
    }

    func testTheDate_UpdatesTheSheet_AndTheRepeatStart() async {
        let sut = await loadedSut()
        let date = Date(timeIntervalSince1970: 0)

        XCTAssertTrue(publishes(sut) { sut.setDate(date) })

        XCTAssertEqual(sut.plain.repeatSheetStart.startDate, date)
    }

    func testOnlyTheFirstInputAbandonsTheSplit() async {
        let sut = await loadedSut()
        sut.plain.setFromAmount("12")
        sut.plain.setCategory(categoryId: "food")

        sut.beginSplit()
        sut.split?.cancelInput()
        XCTAssertNil(sut.split, "The first input was cancelled")

        sut.plain.setCategory(categoryId: nil)
        sut.beginSplit()
        sut.split?.editTotal()
        sut.split?.cancelInput()
        XCTAssertNotNil(sut.split, "A later input only closes")
    }

    func testAnAbandonedSplitFormIsReleased() async {
        let sut = await loadedSut()
        sut.beginSplit()
        weak var split = sut.split

        sut.split?.cancelInput()

        XCTAssertNil(split)
    }
}

// MARK: - Private Methods

private extension AddTransactionCoordinatorTests {
    func loadedSut() async -> AddTransactionSheetViewModel {
        let sut = AddTransactionSheetViewModel(deps: StubFormDeps())
        await waitUntil { !sut.isLoading }
        return sut
    }

    /// Whether `sut` announces a change while `change` runs.
    func publishes(
        _ sut: AddTransactionSheetViewModel,
        during change: () -> Void
    ) -> Bool {
        var didPublish = false
        let subscription = sut.objectWillChange.sink { didPublish = true }
        change()
        subscription.cancel()
        return didPublish
    }
}
