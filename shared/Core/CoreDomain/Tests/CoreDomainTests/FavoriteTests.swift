import XCTest
import CoreDomain

final class FavoriteTests: XCTestCase {
    // MARK: - Codable

    func test_encode_nilCategory_writesEmptyString() throws {
        let favorite = Favorite(type: .transfer, accountId: "acc-1", toAccountId: "acc-2")

        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(favorite)) as? [String: Any]

        XCTAssertEqual(json?["categoryId"] as? String, "", "Older app versions decode categoryId as a non-optional string")
    }

    func test_decode_emptyCategory_isNil() throws {
        let stored = Favorite(type: .transfer, accountId: "acc-1", toAccountId: "acc-2")

        let decoded = try JSONDecoder().decode(Favorite.self, from: JSONEncoder().encode(stored))

        XCTAssertNil(decoded.categoryId)
        XCTAssertEqual(decoded, stored)
    }

    func test_roundTrip_preservesAllFields() throws {
        let favorite = Favorite(
            id: "fav-1",
            type: .expense,
            amount: 12.5,
            accountId: "acc-1",
            categoryId: "food",
            description: "Lunch",
            color: "#FF0000",
            tags: ["work"],
            order: 3,
            createdAt: Date(timeIntervalSince1970: 100),
            updatedAt: Date(timeIntervalSince1970: 200)
        )

        let decoded = try JSONDecoder().decode(Favorite.self, from: JSONEncoder().encode(favorite))

        XCTAssertEqual(decoded, favorite)
    }

    // MARK: - AddTransactionPrefill

    func test_prefill_expenseFavorite_mapsAllFields() {
        let favorite = Favorite(
            id: "fav-lunch",
            type: .expense,
            amount: 12,
            accountId: "acc-1",
            categoryId: "food",
            description: "Lunch",
            tags: ["work"]
        )

        let prefill = AddTransactionPrefill(favorite: favorite)

        XCTAssertEqual(prefill.type, .expense)
        XCTAssertEqual(prefill.fromAccountId, "acc-1")
        XCTAssertNil(prefill.toAccountId)
        XCTAssertEqual(prefill.categoryId, "food")
        XCTAssertEqual(prefill.fromAmount, 12)
        XCTAssertEqual(prefill.tags, ["work"])
    }

    func test_prefill_transferFavorite_carriesDestinationWithoutCategory() {
        let favorite = Favorite(type: .transfer, amount: 100, accountId: "acc-1", toAccountId: "acc-2")

        let prefill = AddTransactionPrefill(favorite: favorite)

        XCTAssertEqual(prefill.type, .transfer)
        XCTAssertEqual(prefill.fromAccountId, "acc-1")
        XCTAssertEqual(prefill.toAccountId, "acc-2")
        XCTAssertNil(prefill.categoryId)
    }

    func test_prefill_incomeFavorite_putsAccountInFromAccountId() {
        // The form reads an income account from `toAccountId ?? fromAccountId`.
        let favorite = Favorite(type: .income, amount: 3200, accountId: "acc-2", categoryId: "salary")

        let prefill = AddTransactionPrefill(favorite: favorite)

        XCTAssertEqual(prefill.fromAccountId, "acc-2")
        XCTAssertNil(prefill.toAccountId)
        XCTAssertEqual(prefill.fromAmount, 3200)
    }

    // MARK: - Transaction Prefill

    func test_descriptionKey_trimsAndLowercases() {
        XCTAssertEqual(Favorite.descriptionKey("  Coffee "), "coffee")
        XCTAssertNil(Favorite.descriptionKey("   "))
        XCTAssertNil(Favorite.descriptionKey(nil))
    }

    func test_initFromTransaction_expense_mapsFromFields() {
        let transaction = Transaction(
            type: .expense,
            fromAmount: 4.5,
            fromAccountId: "cash",
            categoryId: "food",
            description: " Coffee ",
            tags: ["morning"],
            createdAt: Date(timeIntervalSince1970: 100),
            updatedAt: Date(timeIntervalSince1970: 200)
        )

        let favorite = Favorite(transaction: transaction, order: 2)

        XCTAssertEqual(favorite?.type, .expense)
        XCTAssertEqual(favorite?.amount, 4.5)
        XCTAssertEqual(favorite?.accountId, "cash")
        XCTAssertNil(favorite?.toAccountId)
        XCTAssertEqual(favorite?.categoryId, "food")
        XCTAssertEqual(favorite?.description, "Coffee")
        XCTAssertEqual(favorite?.tags, ["morning"])
        XCTAssertEqual(favorite?.order, 2)
        XCTAssertEqual(favorite?.createdAt, Date(timeIntervalSince1970: 100))
        XCTAssertEqual(favorite?.updatedAt, Date(timeIntervalSince1970: 200))
    }

    func test_initFromTransaction_income_usesToFields() {
        let transaction = Transaction(type: .income, fromAmount: 0, toAmount: 3200, fromAccountId: "", toAccountId: "bank", description: "Salary")

        let favorite = Favorite(transaction: transaction, order: 0)

        XCTAssertEqual(favorite?.amount, 3200)
        XCTAssertEqual(favorite?.accountId, "bank")
        XCTAssertNil(favorite?.toAccountId)
    }

    func test_initFromTransaction_transfer_keepsDestination() {
        let transaction = Transaction(type: .transfer, fromAmount: 50, toAmount: 50, fromAccountId: "cash", toAccountId: "bank", description: "Top up")

        let favorite = Favorite(transaction: transaction, order: 0)

        XCTAssertEqual(favorite?.accountId, "cash")
        XCTAssertEqual(favorite?.toAccountId, "bank")
    }

    func test_initFromTransaction_rejectsDraftEmptyDescriptionAndMissingAccount() {
        XCTAssertNil(Favorite(transaction: Transaction(type: .expense, fromAmount: 1, fromAccountId: "cash", description: "Lunch", isDraft: true), order: 0))
        XCTAssertNil(Favorite(transaction: Transaction(type: .expense, fromAmount: 1, fromAccountId: "cash", description: "  "), order: 0))
        XCTAssertNil(Favorite(transaction: Transaction(type: .expense, fromAmount: 1, fromAccountId: "", description: "Lunch"), order: 0))
    }

    func test_apply_keepsIdentityDescriptionColorAndOrder() {
        var favorite = Favorite(id: "fav", accountId: "cash", description: "Lunch", color: "#FF0000", order: 5)
        let transaction = Transaction(type: .expense, fromAmount: 9, fromAccountId: "card", description: "LUNCH")

        XCTAssertTrue(favorite.apply(transaction))

        XCTAssertEqual(favorite.id, "fav")
        XCTAssertEqual(favorite.description, "Lunch")
        XCTAssertEqual(favorite.color, "#FF0000")
        XCTAssertEqual(favorite.order, 5)
        XCTAssertEqual(favorite.accountId, "card")
        XCTAssertEqual(favorite.amount, 9)
    }

    func test_initWithName_namesTheFavoriteAndIgnoresTheDescription() {
        let transaction = Transaction(type: .expense, fromAmount: 4, fromAccountId: "cash", categoryId: "food", description: "Old")

        let favorite = Favorite(transaction: transaction, name: " Taxi ", order: 3)

        XCTAssertEqual(favorite?.description, "Taxi")
        XCTAssertEqual(favorite?.amount, 4)
        XCTAssertEqual(favorite?.categoryId, "food")
        XCTAssertEqual(favorite?.order, 3)
    }

    func test_initWithName_worksWithoutDescription_rejectsEmptyNameDraftAndMissingAccount() {
        XCTAssertNotNil(Favorite(transaction: Transaction(type: .expense, fromAmount: 1, fromAccountId: "cash"), name: "Taxi", order: 0))
        XCTAssertNil(Favorite(transaction: Transaction(type: .expense, fromAmount: 1, fromAccountId: "cash"), name: "  ", order: 0))
        XCTAssertNil(Favorite(transaction: Transaction(type: .expense, fromAmount: 1, fromAccountId: "cash", isDraft: true), name: "Taxi", order: 0))
        XCTAssertNil(Favorite(transaction: Transaction(type: .expense, fromAmount: 1, fromAccountId: ""), name: "Taxi", order: 0))
    }

    func test_applyPrefill_needsNoDescription_andKeepsNameColorAndOrder() {
        var favorite = Favorite(id: "fav", accountId: "cash", description: "Groceries", color: "#FF0000", order: 5)
        let transaction = Transaction(type: .expense, fromAmount: 10, fromAccountId: "card", categoryId: "food", tags: ["week"])

        XCTAssertTrue(favorite.applyPrefill(from: transaction))

        XCTAssertEqual(favorite.description, "Groceries")
        XCTAssertEqual(favorite.color, "#FF0000")
        XCTAssertEqual(favorite.order, 5)
        XCTAssertEqual(favorite.amount, 10)
        XCTAssertEqual(favorite.accountId, "card")
        XCTAssertEqual(favorite.categoryId, "food")
        XCTAssertEqual(favorite.tags, ["week"])
    }

    func test_apply_withoutDescription_leavesFavoriteUnchanged() {
        var favorite = Favorite(id: "fav", accountId: "cash", description: "Lunch")
        let original = favorite

        XCTAssertFalse(favorite.apply(Transaction(type: .expense, fromAmount: 9, fromAccountId: "card")))
        XCTAssertEqual(favorite, original)
    }
}
