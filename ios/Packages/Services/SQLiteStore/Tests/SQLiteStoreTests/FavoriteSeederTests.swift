import CoreDomain
@testable import SQLiteStore
import XCTest

final class FavoriteSeederTests: XCTestCase {
    func testFavorites_OnePerDescription_LatestByDateWins() {
        let transactions = [
            transaction("a", description: "Coffee", amount: 3, date: 300),
            transaction("b", description: "coffee ", amount: 4, date: 100),
            transaction("c", description: "Lunch", amount: 12, date: 200)
        ]

        let favorites = FavoriteSeeder.favorites(from: transactions)

        XCTAssertEqual(favorites.map(\.description), ["Coffee", "Lunch"])
        XCTAssertEqual(favorites.map(\.amount), [3, 12])
        XCTAssertEqual(favorites.map(\.order), [0, 1])
    }

    func testFavorites_SameDate_LatestUpdateWins() {
        let transactions = [
            transaction("a", description: "Coffee", amount: 3, date: 100, updatedAt: 500),
            transaction("b", description: "Coffee", amount: 4, date: 100, updatedAt: 400)
        ]

        XCTAssertEqual(FavoriteSeeder.favorites(from: transactions).map(\.amount), [3])
    }

    func testFavorites_SkipsDraftsAndEmptyDescriptions() {
        let transactions = [
            transaction("a", description: "  ", amount: 1, date: 100),
            transaction("b", description: nil, amount: 1, date: 100),
            transaction("c", description: "Coffee", amount: 9, date: 300, isDraft: true),
            transaction("d", description: "Coffee", amount: 3, date: 200)
        ]

        XCTAssertEqual(FavoriteSeeder.favorites(from: transactions).map(\.amount), [3])
    }
}

// MARK: - Private Methods

private extension FavoriteSeederTests {
    func transaction(
        _ id: String,
        description: String?,
        amount: Amount,
        date: TimeInterval,
        updatedAt: TimeInterval = 0,
        isDraft: Bool = false
    ) -> Transaction {
        Transaction(
            id: id,
            type: .expense,
            fromAmount: amount,
            fromAccountId: "cash",
            description: description,
            date: Date(timeIntervalSince1970: date),
            isDraft: isDraft,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }
}
