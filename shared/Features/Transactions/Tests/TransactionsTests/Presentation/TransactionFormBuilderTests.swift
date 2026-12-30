import CoreDomain
import XCTest
@testable import Transactions

/// What the Add Transaction sheet saves, built from what the form holds.
final class TransactionFormBuilderTests: XCTestCase {
    // MARK: - Plain transaction

    func testExpense_LeavesFromAccountAndKeepsTheFormFields() {
        let transaction = builder(type: .expense).transaction(
            id: "tx",
            amount: 12.5,
            toAmount: 0,
            fromAccountId: "card",
            toAccountId: nil,
            categoryId: "food",
            now: now
        )

        XCTAssertEqual(transaction.id, "tx")
        XCTAssertEqual(transaction.type, .expense)
        XCTAssertEqual(transaction.fromAmount, 12.5)
        XCTAssertEqual(transaction.toAmount, 0)
        XCTAssertEqual(transaction.fromAccountId, "card")
        XCTAssertEqual(transaction.toAccountId, "")
        XCTAssertEqual(transaction.categoryId, "food")
        XCTAssertEqual(transaction.description, "Lunch")
        XCTAssertEqual(transaction.notes, "With Ann")
        XCTAssertEqual(transaction.tags, ["work"])
        XCTAssertEqual(transaction.date, date)
        XCTAssertEqual(transaction.createdBy, "Ann")
        XCTAssertEqual(transaction.createdAt, now)
        XCTAssertEqual(transaction.updatedAt, now)
        XCTAssertFalse(transaction.isDraft)
    }

    func testIncome_StoresAmountAndAccountOnTheToSide() {
        let transaction = builder(type: .income).transaction(
            id: "tx",
            amount: 100,
            toAmount: 0,
            fromAccountId: "card",
            toAccountId: nil,
            categoryId: "salary",
            now: now
        )

        XCTAssertEqual(transaction.fromAmount, 0)
        XCTAssertEqual(transaction.toAmount, 100)
        XCTAssertEqual(transaction.fromAccountId, "")
        XCTAssertEqual(transaction.toAccountId, "card")
        XCTAssertEqual(transaction.categoryId, "salary")
    }

    func testTransfer_KeepsItsOwnToAmountAndDropsTheCategory() {
        let transaction = builder(type: .transfer).transaction(
            id: "tx",
            amount: 100,
            toAmount: 92,
            fromAccountId: "usd",
            toAccountId: "eur",
            categoryId: "food",
            now: now
        )

        XCTAssertEqual(transaction.fromAmount, 100)
        XCTAssertEqual(transaction.toAmount, 92)
        XCTAssertEqual(transaction.fromAccountId, "usd")
        XCTAssertEqual(transaction.toAccountId, "eur")
        XCTAssertNil(transaction.categoryId)
    }

    func testTransfer_WithoutToAmount_ArrivesAsSentAmount() {
        let transaction = builder(type: .transfer).transaction(
            id: "tx",
            amount: 100,
            toAmount: 0,
            fromAccountId: "usd",
            toAccountId: nil,
            categoryId: nil,
            now: now
        )

        XCTAssertEqual(transaction.toAmount, 100)
        XCTAssertEqual(transaction.toAccountId, "", "No account picked: empty, not nil")
    }

    func testEmptyDescriptionAndNotesAreNil() {
        let transaction = builder(type: .expense, description: "", notes: "").transaction(
            id: "tx",
            amount: 5,
            toAmount: 0,
            fromAccountId: "card",
            toAccountId: nil,
            categoryId: nil,
            now: now
        )

        XCTAssertNil(transaction.description)
        XCTAssertNil(transaction.notes)
    }

    func testEditing_HasNoCreator() {
        let transaction = builder(type: .expense, createdBy: nil).transaction(
            id: "tx",
            amount: 5,
            toAmount: 0,
            fromAccountId: "card",
            toAccountId: nil,
            categoryId: nil,
            now: now
        )

        XCTAssertNil(transaction.createdBy)
    }

    // MARK: - Split

    /// A split is its parts (ADR 0067): no parent record, and every part carries the split's
    /// `groupId`, tags, description and note.
    func testSplit_WritesOnlyTheParts_EachWithTheGroupIdAndTheSharedFields() {
        let breakdown = SplitBreakdown(
            total: 120,
            parts: [
                SplitPart(id: "a", categoryId: "food", amount: 80),
                SplitPart(id: "b", categoryId: "bus", amount: 40, createdAt: earlier)
            ]
        )

        let parts = builder(type: .expense).split(breakdown, accountId: "card", groupId: "group", firstPartId: nil, now: now)

        XCTAssertEqual(parts.map(\.id), ["a", "b"])
        XCTAssertEqual(parts.map(\.groupId), ["group", "group"])
        XCTAssertEqual(parts.map(\.categoryId), ["food", "bus"])
        XCTAssertEqual(parts.map(\.fromAmount), [80, 40])
        XCTAssertEqual(parts.map(\.createdAt), [now, earlier], "A saved part keeps its creation time")
        XCTAssertEqual(parts.map(\.updatedAt), [now, now])
        XCTAssertTrue(parts.allSatisfy { $0.tags == ["work"] && $0.description == "Lunch" && $0.notes == "With Ann" })
        XCTAssertTrue(parts.allSatisfy { $0.fromAccountId == "card" && $0.date == date && $0.createdBy == "Ann" })
    }

    func testSplit_EmptyDescriptionAndNote_AreNilOnEveryPart() {
        let breakdown = SplitBreakdown(total: 10, parts: [SplitPart(id: "a", categoryId: "food", amount: 10)])

        let parts = builder(type: .expense, description: "", notes: "")
            .split(breakdown, accountId: "card", groupId: "group", firstPartId: nil, now: now)

        XCTAssertNil(parts.first?.description)
        XCTAssertNil(parts.first?.notes)
    }

    /// A confirmed draft's occurrence id goes to the first part, so no device makes that occurrence again.
    func testSplit_FirstPartId_ReplacesOnlyTheFirstRowsId() {
        let breakdown = SplitBreakdown(
            total: 30,
            parts: [SplitPart(id: "a", categoryId: "food", amount: 10), SplitPart(id: "b", categoryId: "bus", amount: 20)]
        )

        let parts = builder(type: .expense)
            .split(breakdown, accountId: "card", groupId: "group", firstPartId: "occurrence", now: now)

        XCTAssertEqual(parts.map(\.id), ["occurrence", "b"])
    }

    func testSplit_Income_StoresAmountsAndAccountOnTheToSide() {
        let breakdown = SplitBreakdown(total: 100, parts: [SplitPart(id: "a", categoryId: "salary", amount: 100)])

        let parts = builder(type: .income).split(breakdown, accountId: "card", groupId: "group", firstPartId: nil, now: now)

        XCTAssertEqual(parts.first?.fromAmount, 0)
        XCTAssertEqual(parts.first?.toAmount, 100)
        XCTAssertEqual(parts.first?.fromAccountId, "")
        XCTAssertEqual(parts.first?.toAccountId, "card")
    }

    // MARK: - Private Variables

    private let date = Date(timeIntervalSince1970: 1_700_000_000)
    private let now = Date(timeIntervalSince1970: 1_700_100_000)
    private let earlier = Date(timeIntervalSince1970: 1_600_000_000)
}

// MARK: - Private Methods

private extension TransactionFormBuilderTests {
    func builder(
        type: TransactionType,
        description: String = "Lunch",
        notes: String = "With Ann",
        createdBy: String? = "Ann"
    ) -> TransactionFormBuilder {
        TransactionFormBuilder(
            type: type,
            date: date,
            tags: ["work"],
            description: description,
            notes: notes,
            createdBy: createdBy
        )
    }
}
