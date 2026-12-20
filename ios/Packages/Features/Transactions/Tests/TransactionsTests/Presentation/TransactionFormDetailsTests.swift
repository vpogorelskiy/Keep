import CoreDomain
import FactoryKit
import TestSupport
import XCTest
@testable import Transactions

/// The fields the plain and the split form share.
@MainActor
final class TransactionFormDetailsTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() async throws {
        _ = StubFormDeps.registerContainer()
    }

    override func tearDown() async throws {
        Container.shared.reset()
    }

    func testAnAccountPickedInOneFormIsInTheOther() async {
        let deps = StubFormDeps()
        let sut = await loadedDetails(deps)
        let plain = PlainFormViewModel(deps: deps, details: sut, mode: .create())
        let split = makeSplit(sut)

        split.selectAccount(accountId: "card")

        XCTAssertEqual(split.state.currency, "EUR")
        guard case .expense(let amount, _) = plain.state.amountType else { return XCTFail("Expected an expense") }
        XCTAssertEqual(amount.currency, "EUR")
    }

    func testListenersReadTheNewValue() async {
        let sut = await loadedDetails(StubFormDeps())
        var heard: [String] = []
        let subscription = sut.changes.sink { _ in heard.append(sut.fields.notes) }

        sut.update { $0.notes = "Weekly" }

        XCTAssertEqual(heard, ["Weekly"])
        subscription.cancel()
    }

    func testADeletedAccountIsReplaced() async {
        let deps = StubFormDeps()
        let sut = await loadedDetails(deps)
        sut.update { $0.accountId = "card" }

        deps.accounts.send([StubFormDeps.cash])
        await waitUntil { sut.accounts.count == 1 }

        XCTAssertEqual(sut.fields.accountId, "cash")
    }

    func testToggleTag_AddsThenRemoves_AndSuggestsItAfterwards() async {
        let sut = await loadedDetails(StubFormDeps(recentTags: ["work"]))

        sut.toggleTag("trip")
        XCTAssertEqual(sut.fields.tags, ["trip"])

        sut.toggleTag("trip")
        XCTAssertEqual(sut.fields.tags, [])
        XCTAssertEqual(sut.tagChips.map(\.value), ["trip", "work"])
        XCTAssertTrue(sut.tagChips.allSatisfy { !$0.isSelected })
    }
}

// MARK: - Private Methods

private extension TransactionFormDetailsTests {
    func loadedDetails(_ deps: StubFormDeps) async -> TransactionFormDetails {
        let details = TransactionFormDetails(deps: deps)
        await waitUntil { details.accounts.count == 2 && details.categories.count == 2 }
        return details
    }

    func makeSplit(_ details: TransactionFormDetails) -> SplitFormViewModel {
        SplitFormViewModel(
            session: .editing(SplitBreakdown(total: 10, parts: [])),
            type: .expense,
            details: details,
            mode: .create(),
            onAbandon: {}
        )
    }
}
