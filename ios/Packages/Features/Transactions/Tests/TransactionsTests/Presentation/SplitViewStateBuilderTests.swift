import Assets
import CoreDomain
import CoreUI
import XCTest
@testable import Transactions

/// The display state of split mode, built from a session without the view model. Money is
/// formatted in en_US, so amounts are asserted as literals; the surrounding sentences come from `Strings`.
final class SplitViewStateBuilderTests: XCTestCase {
    // MARK: - Rows and totals

    func testRows_NameTheirCategory_OrSayNoCategory() {
        let state = builder().build(from: session(total: 100, parts: [part("a", "food", 62.40), part("b", nil, 10)]))

        XCTAssertEqual(state.rows.map(\.id), ["a", "b"])
        XCTAssertEqual(state.rows.map(\.title), ["Food", Strings.Transactions.formNoCategory])
        XCTAssertEqual(state.rows.map(\.iconId), ["fork", nil])
        XCTAssertEqual(state.rows.map(\.amountText), ["$62.40", "$10.00"])
    }

    func testTotalValue_IsTheTypedForm_AndCarriesAccountCurrencyAndKind() {
        let account = SelectionRowViewModel.State.loaded(icon: "card", title: "Visa", colorHex: nil)

        let expense = builder(account: account).build(from: session(total: 120.5, parts: []))
        let income = builder(type: .income).build(from: session(total: 120, parts: []))

        XCTAssertEqual(expense.totalValue, "120.5")
        XCTAssertEqual(expense.currency, "USD")
        XCTAssertEqual(expense.kind, .expense)
        guard case .loaded(_, let accountTitle, _) = expense.account else { return XCTFail("Expected the account row") }
        XCTAssertEqual(accountTitle, "Visa")
        XCTAssertEqual(income.kind, .income)
    }

    func testProgress_ShowsAssignedOfTotal() {
        let state = builder().build(from: session(total: 120, parts: [part("a", "food", 95.40)]))

        XCTAssertEqual(state.progressText, Strings.Transactions.splitProgress(assigned: "$95.40", total: "$120.00"))
        XCTAssertFalse(state.isOver)
    }

    // MARK: - Balance

    func testBalance_Balanced() {
        let state = builder().build(from: session(total: 100, parts: [part("a", "food", 100)]))

        guard case .balanced = state.balance else { return XCTFail("Expected balanced") }
    }

    func testBalance_Remaining_NamesTheUnassignedAmount() {
        let state = builder().build(from: session(total: 100, parts: [part("a", "food", 60)]))

        guard case .remaining(let amountText) = state.balance else { return XCTFail("Expected remaining") }
        XCTAssertEqual(amountText, "$40.00")
    }

    func testBalance_Over_NamesTheOverageAndTheNewTotal() {
        let state = builder().build(from: session(total: 100, parts: [part("a", "food", 110)]))

        guard case let .over(overByText, newTotalText) = state.balance else { return XCTFail("Expected over") }
        XCTAssertTrue(state.isOver)
        XCTAssertEqual(overByText, Strings.Transactions.splitOverBy("$10.00"))
        XCTAssertEqual(newTotalText, Strings.Transactions.splitNewTotal("$110.00"))
    }

    // MARK: - Input sheets

    func testNoInput_NoSheet() {
        XCTAssertNil(builder().build(from: session(total: 100, parts: [])).input)
    }

    func testTotalInput_HintsTheAssignedSum_OnlyWhenThereAreParts() {
        var empty = session(total: 100, parts: [])
        empty.editTotal(currencyCode: "USD")
        var withParts = session(total: 100, parts: [part("a", "food", 60)])
        withParts.editTotal(currencyCode: "USD")

        let emptyInput = builder().build(from: empty).input
        let partsInput = builder().build(from: withParts).input

        XCTAssertEqual(emptyInput?.kind, .total)
        XCTAssertEqual(emptyInput?.title, Strings.Transactions.splitReceiptTotal)
        XCTAssertNil(emptyInput?.hint)
        XCTAssertEqual(partsInput?.hint, Strings.Transactions.splitAssignedHint("$60.00"))
        XCTAssertEqual(partsInput?.confirmTitle, Strings.Common.done)
    }

    func testAddCategoryInput_HintsWhatStaysUnassigned_AndNeedsACategory() {
        var split = session(total: 100, parts: [part("a", "food", 60)])
        split.addPart()

        let input = builder().build(from: split).input

        XCTAssertEqual(input?.kind, .part(isEditing: false))
        XCTAssertEqual(input?.title, Strings.Transactions.splitAddCategoryTitle)
        XCTAssertEqual(input?.confirmTitle, Strings.Common.add)
        XCTAssertEqual(input?.hint, Strings.Transactions.splitLeftHint("$40.00"))
        XCTAssertEqual(input?.isHintNegative, false)
        XCTAssertEqual(input?.isConfirmEnabled, false, "No category and no amount yet")
        guard case .empty = input?.category else { return XCTFail("Expected no category yet") }
    }

    func testEditCategoryInput_HintsTheOverage_WhenTheTypedAmountPassesTheTotal() {
        var split = session(total: 100, parts: [part("a", "food", 60)])
        split.editPart(id: "a", currencyCode: "USD")
        split.pressKey(.delete)
        split.pressKey(.delete)
        for digit in [1, 3, 0] { split.pressKey(.digit(digit)) }

        let input = builder().build(from: split).input

        XCTAssertEqual(input?.kind, .part(isEditing: true))
        XCTAssertEqual(input?.title, Strings.Transactions.splitEditCategoryTitle)
        XCTAssertEqual(input?.amountValue, "130")
        XCTAssertEqual(input?.isHintNegative, true)
        XCTAssertEqual(input?.hint, Strings.Transactions.splitOverHint("$30.00"))
        guard case .loaded(_, let title, _) = input?.category else { return XCTFail("Expected the part's category") }
        XCTAssertEqual(title, "Food")
    }

    func testRemainderInput_ShowsOnlyThePicker_AndIsNotConfirmable() {
        var split = session(total: 100, parts: [part("a", "food", 60)])
        split.assignRemaining()

        let input = builder().build(from: split).input

        XCTAssertEqual(input?.kind, .remainderCategory)
        XCTAssertEqual(input?.title, Strings.Transactions.splitAssignRemaining)
        XCTAssertNil(input?.hint)
        XCTAssertEqual(input?.isConfirmEnabled, false)
    }

    func testCategoryType_FollowsTheTransactionType() {
        var split = session(total: 100, parts: [])
        split.editTotal(currencyCode: "USD")

        XCTAssertEqual(builder(type: .expense).build(from: split).input?.categoryType, .expense)
        XCTAssertEqual(builder(type: .income).build(from: split).input?.categoryType, .income)
    }

    // MARK: - Category row

    func testCategoryRow_LoadedOrPlaceholder() {
        let loaded = SplitViewStateBuilder.categoryRow(categoryId: "food", categories: categories)
        let missing = SplitViewStateBuilder.categoryRow(categoryId: "gone", categories: categories)
        let none = SplitViewStateBuilder.categoryRow(categoryId: nil, categories: categories)

        guard case .loaded(let icon, let title, _) = loaded else { return XCTFail("Expected a loaded row") }
        XCTAssertEqual(icon, "fork")
        XCTAssertEqual(title, "Food")
        for row in [missing, none] {
            guard case .empty(let placeholder) = row else { return XCTFail("Expected the placeholder") }
            XCTAssertEqual(placeholder, Strings.Transactions.formNoCategory)
        }
    }

    // MARK: - Private Variables

    private let categories = [
        SpendingCategory(id: "food", name: "Food", icon: "fork", type: .expense),
        SpendingCategory(id: "salary", name: "Salary", icon: "bag", type: .income)
    ]
}

// MARK: - Private Methods

private extension SplitViewStateBuilderTests {
    func builder(
        type: TransactionType = .expense,
        account: SelectionRowViewModel.State = .empty(placeholder: "")
    ) -> SplitViewStateBuilder {
        SplitViewStateBuilder(
            categories: categories,
            account: account,
            currency: "USD",
            type: type,
            locale: Locale(identifier: "en_US")
        )
    }

    func session(total: Amount, parts: [SplitPart]) -> SplitSession {
        .editing(SplitBreakdown(total: total, parts: parts))
    }

    func part(_ id: String, _ categoryId: String?, _ amount: Amount) -> SplitPart {
        SplitPart(id: id, categoryId: categoryId, amount: amount)
    }
}
