import CoreDomain
import Foundation

/// Builds the initial favorites of a new local store from the document's transactions.
///
/// Favorites are personal and not synced, so a device that hydrates from the document starts
/// with one favorite per distinct transaction description instead.
enum FavoriteSeeder {
    /// One favorite per description (matched by `Favorite.descriptionKey`), prefilled from the
    /// latest transaction with it: by `date`, then `updatedAt`. Ordered most recent first.
    static func favorites(from transactions: [Transaction]) -> [Favorite] {
        var latest: [String: Transaction] = [:]
        for transaction in transactions {
            guard let key = Favorite.descriptionKey(transaction.description),
                  Favorite(transaction: transaction, order: 0) != nil else { continue }
            if let current = latest[key], !isLater(transaction, than: current) { continue }
            latest[key] = transaction
        }
        return latest.values
            .sorted { isLater($0, than: $1) }
            .enumerated()
            .compactMap { index, transaction in Favorite(transaction: transaction, order: index) }
    }
}

// MARK: - Private Methods

private extension FavoriteSeeder {
    static func isLater(_ lhs: Transaction, than rhs: Transaction) -> Bool {
        (lhs.date, lhs.updatedAt) > (rhs.date, rhs.updatedAt)
    }
}
