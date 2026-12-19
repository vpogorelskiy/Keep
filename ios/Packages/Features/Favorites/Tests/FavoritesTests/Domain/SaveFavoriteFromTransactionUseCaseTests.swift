import CoreDomain
import FavoritesApi
import Foundation
import XCTest

@testable import Favorites

final class SaveFavoriteFromTransactionUseCaseTests: XCTestCase {
    private var repository: MockFavoriteRepository!
    private var sut: SaveFavoriteFromTransactionUseCaseImpl!

    override func setUp() {
        super.setUp()
        repository = MockFavoriteRepository()
        sut = SaveFavoriteFromTransactionUseCaseImpl(repository: repository)
    }

    override func tearDown() {
        repository = nil
        sut = nil
        super.tearDown()
    }

    // MARK: - New name

    func testNew_CreatesFavoriteWithTheNameAtTheEnd() async throws {
        repository.favorites = [Favorite(accountId: "acc1", categoryId: "cat1", description: "Lunch", order: 4)]
        let transaction = Transaction(
            type: .expense,
            fromAmount: 3.5,
            fromAccountId: "acc1",
            categoryId: "cat1",
            tags: ["morning"]
        )

        try await sut.execute(transaction: transaction, target: .new(name: " Coffee "))

        XCTAssertEqual(repository.createdFavorites.count, 1)
        let favorite = try XCTUnwrap(repository.createdFavorites.first)
        XCTAssertEqual(favorite.description, "Coffee")
        XCTAssertEqual(favorite.type, .expense)
        XCTAssertEqual(favorite.amount, 3.5)
        XCTAssertEqual(favorite.accountId, "acc1")
        XCTAssertNil(favorite.toAccountId)
        XCTAssertEqual(favorite.categoryId, "cat1")
        XCTAssertEqual(favorite.tags, ["morning"])
        XCTAssertEqual(favorite.order, 5)
    }

    func testNew_IgnoresTheTransactionsDescription() async throws {
        let transaction = Transaction(type: .expense, fromAmount: 3, fromAccountId: "acc1", description: "Old name")

        try await sut.execute(transaction: transaction, target: .new(name: "Taxi"))

        XCTAssertEqual(repository.createdFavorites.first?.description, "Taxi")
    }

    func testNew_SameNameAsAnExistingFavorite_StillCreatesOne() async throws {
        repository.favorites = [Favorite(id: "fav1", accountId: "acc1", description: "Coffee", order: 0)]
        let transaction = Transaction(type: .expense, fromAmount: 5, fromAccountId: "acc1")

        try await sut.execute(transaction: transaction, target: .new(name: "coffee"))

        XCTAssertTrue(repository.updatedFavorites.isEmpty, "Favorites are never matched by name")
        XCTAssertEqual(repository.createdFavorites.count, 1)
    }

    func testNew_Income_UsesToAmountAndToAccount() async throws {
        let transaction = Transaction(
            type: .income,
            fromAmount: 0,
            toAmount: 1000,
            fromAccountId: "",
            toAccountId: "acc1",
            categoryId: "salary"
        )

        try await sut.execute(transaction: transaction, target: .new(name: "Salary"))

        let favorite = try XCTUnwrap(repository.createdFavorites.first)
        XCTAssertEqual(favorite.type, .income)
        XCTAssertEqual(favorite.amount, 1000)
        XCTAssertEqual(favorite.accountId, "acc1")
        XCTAssertNil(favorite.toAccountId)
    }

    func testNew_Transfer_KeepsBothAccountsAndNoCategory() async throws {
        let transaction = Transaction(type: .transfer, fromAmount: 200, toAmount: 180, fromAccountId: "acc1", toAccountId: "acc2")

        try await sut.execute(transaction: transaction, target: .new(name: "Savings"))

        let favorite = try XCTUnwrap(repository.createdFavorites.first)
        XCTAssertEqual(favorite.amount, 200)
        XCTAssertEqual(favorite.accountId, "acc1")
        XCTAssertEqual(favorite.toAccountId, "acc2")
        XCTAssertNil(favorite.categoryId)
    }

    func testNew_ZeroAmount_StoresNoAmount() async throws {
        let transaction = Transaction(type: .expense, fromAmount: 0, fromAccountId: "acc1")

        try await sut.execute(transaction: transaction, target: .new(name: "Taxi"))

        XCTAssertNil(repository.createdFavorites.first?.amount)
    }

    func testNew_EmptyNameOrDraft_WritesNothing() async throws {
        try await sut.execute(transaction: Transaction(type: .expense, fromAmount: 3, fromAccountId: "acc1"), target: .new(name: "  "))
        try await sut.execute(
            transaction: Transaction(type: .expense, fromAmount: 3, fromAccountId: "acc1", isDraft: true),
            target: .new(name: "Coffee")
        )

        XCTAssertTrue(repository.createdFavorites.isEmpty)
    }

    // MARK: - Picked favorite

    func testExisting_UpdatesThatFavoriteById_KeepingNameColorAndOrder() async throws {
        repository.favorites = [
            Favorite(id: "fav1", accountId: "acc1", categoryId: "cat1", description: "Coffee", color: "#AABBCC", order: 2),
            Favorite(id: "fav2", accountId: "acc1", categoryId: "cat1", description: "Lunch", order: 3)
        ]
        let transaction = Transaction(type: .expense, fromAmount: 5, fromAccountId: "acc2", categoryId: "cat2", description: "Lunch")

        try await sut.execute(transaction: transaction, target: .existing(id: "fav1"))

        XCTAssertTrue(repository.createdFavorites.isEmpty)
        XCTAssertEqual(repository.updatedFavorites.count, 1)
        let favorite = try XCTUnwrap(repository.updatedFavorites.first)
        XCTAssertEqual(favorite.id, "fav1", "Matched by id, not by the transaction's description")
        XCTAssertEqual(favorite.description, "Coffee")
        XCTAssertEqual(favorite.color, "#AABBCC")
        XCTAssertEqual(favorite.order, 2)
        XCTAssertEqual(favorite.amount, 5)
        XCTAssertEqual(favorite.accountId, "acc2")
        XCTAssertEqual(favorite.categoryId, "cat2")
    }

    func testExisting_AnyAmountFavorite_TakesTheTransactionsAmount() async throws {
        repository.favorites = [Favorite(id: "fav1", accountId: "acc1", description: "Groceries")]
        let transaction = Transaction(type: .expense, fromAmount: 10, fromAccountId: "acc1")

        try await sut.execute(transaction: transaction, target: .existing(id: "fav1"))

        XCTAssertEqual(repository.updatedFavorites.first?.amount, 10)
    }

    func testExisting_DeletedMeanwhile_WritesNothing() async throws {
        let transaction = Transaction(type: .expense, fromAmount: 5, fromAccountId: "acc1")

        try await sut.execute(transaction: transaction, target: .existing(id: "gone"))

        XCTAssertTrue(repository.updatedFavorites.isEmpty)
        XCTAssertTrue(repository.createdFavorites.isEmpty, "A deleted favorite isn't recreated")
    }

    func testExisting_Draft_WritesNothing() async throws {
        repository.favorites = [Favorite(id: "fav1", accountId: "acc1", description: "Coffee")]
        let transaction = Transaction(type: .expense, fromAmount: 5, fromAccountId: "acc1", isDraft: true)

        try await sut.execute(transaction: transaction, target: .existing(id: "fav1"))

        XCTAssertTrue(repository.updatedFavorites.isEmpty)
    }

    // MARK: - Errors

    func testRepositoryError_IsRethrown() async {
        repository.shouldThrowError = true
        let transaction = Transaction(type: .expense, fromAmount: 5, fromAccountId: "acc1")

        do {
            try await sut.execute(transaction: transaction, target: .new(name: "Coffee"))
            XCTFail("Expected the repository error")
        } catch {
            XCTAssertEqual(error as? TestError, .generic)
        }
        do {
            try await sut.execute(transaction: transaction, target: .existing(id: "fav1"))
            XCTFail("Expected the repository error")
        } catch {
            XCTAssertEqual(error as? TestError, .generic)
        }
    }
}
