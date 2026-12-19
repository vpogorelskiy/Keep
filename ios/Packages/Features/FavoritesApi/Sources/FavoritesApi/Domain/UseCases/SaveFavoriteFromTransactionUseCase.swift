import CoreDomain
import Foundation

/// Which favorite a saved transaction is written to: the one picked with the form's star, or a new one
/// under the name typed there.
public enum FavoriteSaveTarget: Equatable, Sendable {
    case existing(id: String)
    case new(name: String)
}

/// Saves the favorite the user chose with the transaction form's star (ADR 0066).
///
/// Updates the picked favorite from the saved transaction (type, amount, accounts, category, tags; its name,
/// color and order stay) or creates one with the typed name at the end of the list. Favorites are matched by
/// id only, never by the transaction's description. A picked favorite deleted meanwhile, a draft and a
/// transaction without an account for its type are skipped and logged.
public protocol SaveFavoriteFromTransactionUseCase {
    func execute(
        transaction: Transaction,
        target: FavoriteSaveTarget
    ) async throws
}
