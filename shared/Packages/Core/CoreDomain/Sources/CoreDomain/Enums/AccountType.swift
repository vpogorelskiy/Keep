import Foundation

/// Kind of account. The raw values are stored in the synced document (`docs/contracts/sync-document.md`)
/// and the local store, so they never change; read stored values with `init(storedValue:)` (SwiftLint flags
/// `AccountType(rawValue:)` elsewhere). The case order is the order of the account type picker.
public enum AccountType: String, CaseIterable, Sendable {
    case cash
    case bankAccount
    case savings
    case eWallet
    case creditCard
    case loan
    case investment
    case other

    // MARK: - Public Variables

    public static var `default`: AccountType { .cash }

    // MARK: - Constructors

    /// Reads a stored raw value. Retired values map to their replacement (`debitCard` is a bank account:
    /// the card spends that account's money), and values this version doesn't know (written by a newer
    /// app) read as `.other`, so an account never fails to load because of its type.
    public init(storedValue: String) {
        if let type = AccountType(rawValue: storedValue) {
            self = type
        } else if storedValue == Constants.retiredDebitCard {
            self = .bankAccount
        } else {
            self = .other
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let retiredDebitCard = "debitCard"
    }
}

// MARK: - Codable

extension AccountType: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(storedValue: try container.decode(String.self))
    }
}
