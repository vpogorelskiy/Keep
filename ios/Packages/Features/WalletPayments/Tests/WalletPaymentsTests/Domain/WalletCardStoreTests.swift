import WalletPaymentsApi
import XCTest
@testable import WalletPayments

final class WalletCardStoreTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() {
        super.setUp()
        defaults = MockUserDefaultsStorage()
        sut = WalletCardStore(userDefaults: defaults)
    }

    // MARK: - Recording

    func testRecord_addsANewCardFollowingTheDefault() {
        sut.record(cardName: "DebitMastercard")

        XCTAssertEqual(sut.cards(), [WalletCard(name: "DebitMastercard")])
    }

    func testRecord_knownCard_keepsItsAccount() {
        sut.record(cardName: "DebitMastercard")
        sut.assign(accountId: "acc", toCard: "DebitMastercard")

        sut.record(cardName: "DebitMastercard")

        XCTAssertEqual(sut.cards(), [WalletCard(name: "DebitMastercard", accountId: "acc")])
    }

    func testCards_byName() {
        sut.record(cardName: "Visa Debit")
        sut.record(cardName: "debitMastercard")
        sut.record(cardName: "Card 10")
        sut.record(cardName: "Card 9")

        XCTAssertEqual(sut.cards().map(\.name), ["Card 9", "Card 10", "debitMastercard", "Visa Debit"])
    }

    func testCards_surviveANewStoreOnTheSameDefaults() {
        sut.record(cardName: "A")
        sut.assign(accountId: "acc", toCard: "A")

        let reopened = WalletCardStore(userDefaults: defaults)

        XCTAssertEqual(reopened.cards().first?.accountId, "acc")
    }

    // MARK: - Assigning

    func testAssign_thenAssignedAccountId() {
        sut.record(cardName: "A")

        sut.assign(accountId: "acc", toCard: "A")

        XCTAssertEqual(sut.assignedAccountId(forCard: "A", existingAccountIds: ["acc"]), "acc")
    }

    func testAssignNil_followsTheDefaultAgain() {
        sut.record(cardName: "A")
        sut.assign(accountId: "acc", toCard: "A")

        sut.assign(accountId: nil, toCard: "A")

        XCTAssertNil(sut.assignedAccountId(forCard: "A", existingAccountIds: ["acc"]))
    }

    func testAssign_unknownCard_changesNothing() {
        sut.assign(accountId: "acc", toCard: "Unknown")

        XCTAssertTrue(sut.cards().isEmpty)
    }

    func testUnassignedOrUnknownCard_hasNoAccount() {
        sut.record(cardName: "A")

        XCTAssertNil(sut.assignedAccountId(forCard: "A", existingAccountIds: ["acc"]))
        XCTAssertNil(sut.assignedAccountId(forCard: "Unknown", existingAccountIds: ["acc"]))
    }

    func testAssignedAccountGone_isClearedForGood() {
        sut.record(cardName: "A")
        sut.assign(accountId: "deleted", toCard: "A")

        XCTAssertNil(sut.assignedAccountId(forCard: "A", existingAccountIds: ["other"]))
        XCTAssertNil(sut.cards().first?.accountId)
    }

    // MARK: - Unreadable data

    func testUnreadableStoredData_startsANewList() {
        defaults.set(Data("not json".utf8), forKey: "walletPayments.cards")

        XCTAssertTrue(sut.cards().isEmpty)
        sut.record(cardName: "A")
        XCTAssertEqual(sut.cards().map(\.name), ["A"])
    }

    func testCardsStoredWithDates_stillLoad() {
        // TestFlight 0.9 (17, 18) stored firstSeen and lastSeen with each card.
        let stored = #"[{"name":"Visa","accountId":"acc","firstSeen":0,"lastSeen":86400}]"#
        defaults.set(Data(stored.utf8), forKey: "walletPayments.cards")

        XCTAssertEqual(sut.cards(), [WalletCard(name: "Visa", accountId: "acc")])
    }

    // MARK: - Private Variables

    private var defaults: MockUserDefaultsStorage!
    private var sut: WalletCardStore!
}
