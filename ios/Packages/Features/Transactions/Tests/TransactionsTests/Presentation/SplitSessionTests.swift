import CoreDomain
import CoreUI
import XCTest
@testable import Transactions

final class SplitSessionTests: XCTestCase {
    // MARK: - SplitBreakdown

    func testBreakdown_RemainderAndAssigned() {
        let breakdown = SplitBreakdown(total: 120, parts: [part("a", 62.40), part("b", 33)])

        XCTAssertEqual(breakdown.assigned, 95.40)
        XCTAssertEqual(breakdown.remainder, 24.60)
        XCTAssertFalse(breakdown.isOver)
        XCTAssertFalse(breakdown.canSave)
    }

    func testBreakdown_CanSave_OnlyWhenRemainderIsZero() {
        XCTAssertTrue(SplitBreakdown(total: 100, parts: [part("a", 100)]).canSave)
        XCTAssertFalse(SplitBreakdown(total: 100, parts: [part("a", 110)]).canSave)
        XCTAssertFalse(SplitBreakdown(total: 0, parts: []).canSave)
    }

    func testBreakdown_Over_ReportsOverage_WithoutChangingTotal() {
        let breakdown = SplitBreakdown(total: 120, parts: [part("a", 130)])

        XCTAssertTrue(breakdown.isOver)
        XCTAssertEqual(breakdown.overage, 10)
        XCTAssertEqual(breakdown.total, 120, "The total never changes on its own")
    }

    func testBreakdown_SetTotalToAssigned_ClearsOverState() {
        var breakdown = SplitBreakdown(total: 120, parts: [part("a", 130)])

        breakdown.setTotalToAssigned()

        XCTAssertEqual(breakdown.total, 130)
        XCTAssertFalse(breakdown.isOver)
        XCTAssertTrue(breakdown.canSave)
    }

    func testBreakdown_RemainderExcludingPart() {
        let breakdown = SplitBreakdown(total: 100, parts: [part("a", 40), part("b", 30)])

        XCTAssertEqual(breakdown.remainder(excluding: "a"), 70)
        XCTAssertEqual(breakdown.remainder(excluding: nil), 30)
    }

    // MARK: - Entry table

    func testBegin_ZeroAmount_NoCategory_OpensReceiptTotal() {
        let session = begin(0, nil)

        XCTAssertEqual(session.input, .total(text: "", nextCategoryId: nil))
        XCTAssertTrue(session.isProvisional)
    }

    func testBegin_ZeroAmount_Category_OpensReceiptTotal_ThenCategory() {
        var session = begin(0, "food")
        XCTAssertEqual(session.input, .total(text: "", nextCategoryId: "food"))

        type("120", into: &session)
        XCTAssertTrue(session.confirmInput(currencyCode: "USD"))

        XCTAssertEqual(session.breakdown.total, 120)
        XCTAssertEqual(session.input, .part(partId: nil, text: "", categoryId: "food"))
        XCTAssertFalse(session.isProvisional, "The split is real once the first input is done")
    }

    func testBegin_Amount_NoCategory_NoInput_AmountBecomesTotal() {
        let session = begin(120, nil)

        XCTAssertNil(session.input)
        XCTAssertEqual(session.breakdown.total, 120)
        XCTAssertEqual(session.breakdown.remainder, 120)
        XCTAssertFalse(session.isProvisional)
    }

    func testBegin_Amount_Category_OpensCategoryWithEmptyAmount() {
        let session = begin(120, "food")

        XCTAssertEqual(session.input, .part(partId: nil, text: "", categoryId: "food"))
        XCTAssertEqual(session.breakdown.total, 120)
        XCTAssertTrue(session.isProvisional)
    }

    func testCancelFirstInput_ReturnsTheOrigin() {
        var session = begin(120, "food")

        XCTAssertEqual(session.cancelInput(), SplitOrigin(fromAmount: "120", categoryId: "food"))
        XCTAssertFalse(session.isProvisional)
    }

    func testCancelLaterInput_DoesNotRevert() {
        var session = begin(120, nil)
        session.addPart()

        XCTAssertNil(session.cancelInput())
        XCTAssertNil(session.input)
    }

    func testCancelTotal_ForgetsTheNextCategory() {
        var session = begin(0, "food")
        _ = session.cancelInput()

        session.editTotal(currencyCode: "USD")
        type("50", into: &session)
        session.confirmInput(currencyCode: "USD")

        XCTAssertNil(session.input, "A later total edit doesn't open Add Category")
    }

    func testEditTotal_IsNotFirstInput_AndStartsNoPartAfterDone() {
        var session = begin(80, nil)
        session.editTotal(currencyCode: "USD")

        XCTAssertEqual(session.input, .total(text: "80", nextCategoryId: nil))
        XCTAssertNil(session.cancelInput())
    }

    // MARK: - Rows

    func testAddPart_AddsRow_AndKeepsTotal() {
        var session = begin(120, "food")
        type("130", into: &session)

        XCTAssertTrue(session.canConfirmInput(currencyCode: "USD"), "Add stays enabled when over")
        session.confirmInput(currencyCode: "USD")

        XCTAssertEqual(session.breakdown.parts.map(\.amount), [130])
        XCTAssertEqual(session.breakdown.total, 120)
        XCTAssertTrue(session.breakdown.isOver)
    }

    func testAddPart_RequiresCategoryAndAmount() {
        var session = begin(120, nil)
        session.addPart()
        type("10", into: &session)
        XCTAssertFalse(session.canConfirmInput(currencyCode: "USD"))

        session.setInputCategory("food")
        XCTAssertTrue(session.canConfirmInput(currencyCode: "USD"))
    }

    func testAssignRemaining_AddsRowWithRemainder() {
        var session = begin(120, nil)
        session.assignRemaining()
        XCTAssertEqual(session.input, .remainderCategory)

        session.assignRemaining(categoryId: "food")

        XCTAssertEqual(session.breakdown.parts.map(\.amount), [120])
        XCTAssertTrue(session.breakdown.canSave)
    }

    func testEditPart_ReplacesAmountAndKeepsId() {
        var session = SplitSession.editing(SplitBreakdown(total: 50, parts: [part("child-1", 20)]))
        session.editPart(id: "child-1", currencyCode: "USD")
        XCTAssertEqual(session.input, .part(partId: "child-1", text: "20", categoryId: "food"))

        type(.delete, .delete, into: &session)
        type("50", into: &session)
        session.confirmInput(currencyCode: "USD")

        XCTAssertEqual(session.breakdown.parts.map(\.id), ["child-1"])
        XCTAssertEqual(session.breakdown.parts.first?.amount, 50)
    }

    func testEditPart_KeepsCreationDate() {
        let created = Date(timeIntervalSince1970: 5)
        var session = SplitSession.editing(
            SplitBreakdown(total: 20, parts: [SplitPart(id: "c1", categoryId: "food", amount: 20, createdAt: created)])
        )
        session.editPart(id: "c1", currencyCode: "USD")
        type(.delete, into: &session)
        session.confirmInput(currencyCode: "USD")

        XCTAssertEqual(session.breakdown.parts.first?.createdAt, created)
        XCTAssertEqual(session.breakdown.parts.first?.amount, 2)
    }

    func testEditPart_UnknownId_OpensNothing() {
        var session = SplitSession.editing(SplitBreakdown(total: 20, parts: [part("a", 20)]))

        session.editPart(id: "missing", currencyCode: "USD")

        XCTAssertNil(session.input)
    }

    func testAssignRemaining_WhenBalancedOrOver_OpensNothing() {
        var balanced = SplitSession.editing(SplitBreakdown(total: 20, parts: [part("a", 20)]))
        balanced.assignRemaining()
        XCTAssertNil(balanced.input)

        var over = SplitSession.editing(SplitBreakdown(total: 20, parts: [part("a", 30)]))
        over.assignRemaining()
        XCTAssertNil(over.input)
    }

    func testAssignRemainingCategory_OutsideItsInput_IsIgnored() {
        var session = begin(120, nil)
        session.addPart()

        session.assignRemaining(categoryId: "food")

        XCTAssertTrue(session.breakdown.parts.isEmpty)
        XCTAssertEqual(session.input, .part(partId: nil, text: "", categoryId: nil))
    }

    func testKeys_WhileAssignRemainingIsOpen_AreIgnored() {
        var session = begin(120, nil)
        session.assignRemaining()

        type("5", into: &session)

        XCTAssertEqual(session.input, .remainderCategory)
        XCTAssertFalse(session.canConfirmInput(currencyCode: "USD"))
    }

    func testInputAmount_RoundsToTheCurrency() {
        var session = begin(0, nil)
        type("10.5", into: &session)

        XCTAssertEqual(session.inputAmount(currencyCode: "USD"), 10.5)
        XCTAssertEqual(session.inputAmount(currencyCode: "JPY"), 11, "JPY has no decimals")
    }

    func testDeletePart() {
        var session = SplitSession.editing(SplitBreakdown(total: 50, parts: [part("a", 20), part("b", 30)]))

        session.deletePart(id: "a")

        XCTAssertEqual(session.breakdown.parts.map(\.id), ["b"])
    }
}

// MARK: - Private Methods

private extension SplitSessionTests {
    /// Starts a split the way Add Transaction does: the typed amount and the picked category.
    func begin(_ amount: Amount, _ categoryId: String?) -> SplitSession {
        SplitSession.begin(
            from: SplitOrigin(fromAmount: amount.isZero ? "" : amount.plainString(), categoryId: categoryId),
            amount: amount
        )
    }

    func part(_ id: String, _ amount: Amount) -> SplitPart {
        SplitPart(id: id, categoryId: "food", amount: amount)
    }

    func type(_ digits: String, into session: inout SplitSession) {
        for character in digits {
            if character == "." {
                session.pressKey(.decimalSeparator)
            } else if let digit = character.wholeNumberValue {
                session.pressKey(.digit(digit))
            }
        }
    }

    func type(_ keys: KeypadKey..., into session: inout SplitSession) {
        keys.forEach { session.pressKey($0) }
    }
}
