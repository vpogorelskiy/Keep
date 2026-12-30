import CoreDomain
import TestSupport
import XCTest
@testable import Transactions

/// The fields the plain and the split form share.
@MainActor
final class TransactionFormDetailsTests: XCTestCase {
    // MARK: - Public Methods

    func testAnAccountPickedInOneFormIsInTheOther() async {
        let deps = StubFormDeps()
        let sut = await loadedDetails(deps)
        let plain = PlainFormViewModel(deps: deps, details: sut, mode: .create())
        let split = makeSplit(deps, sut)

        split.selectAccount(accountId: "card")

        XCTAssertEqual(split.state.currency, "EUR")
        guard case .expense(let amount, _) = plain.state.amountType else { return XCTFail("Expected an expense") }
        XCTAssertEqual(amount.currency, "EUR")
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
        let following = Task {
            async let categories: Void = details.observeCategories()
            async let accounts: Void = details.observeAccounts {}
            _ = await (categories, accounts)
        }
        addTeardownBlock { following.cancel() }
        await waitUntil { details.accounts.count == 2 && details.categories.count == 2 }
        return details
    }

    func makeSplit(
        _ deps: StubFormDeps,
        _ details: TransactionFormDetails
    ) -> SplitFormViewModel {
        SplitFormViewModel(
            deps: deps,
            session: .editing(SplitBreakdown(total: 10, parts: [])),
            type: .expense,
            details: details,
            mode: .create(),
            onAbandon: {}
        )
    }
}
