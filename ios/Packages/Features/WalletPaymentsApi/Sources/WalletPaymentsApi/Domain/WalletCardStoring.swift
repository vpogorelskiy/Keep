import Foundation

/// A card Wallet has sent a payment from, as remembered on this device.
///
/// Wallet sends the card's display name (the issuer's product name, like `DebitMastercard`), not an
/// id, and it can't be renamed in Wallet: two cards of the same product share one entry.
public struct WalletCard: Codable, Equatable, Identifiable, Sendable {
    // MARK: - Public Variables

    public var id: String { name }
    public let name: String
    /// The account its payments go to; `nil` follows the current default account.
    public var accountId: String?

    // MARK: - Constructors

    public init(
        name: String,
        accountId: String? = nil
    ) {
        self.name = name
        self.accountId = accountId
    }
}

/// Card name → account, kept on this device only (like currency pins, ADR 0029).
///
/// Which card pays from which account is a personal setting, and the cards differ per phone.
public protocol WalletCardStoring: AnyObject, Sendable {
    /// Every card received, by name (A–Z, as Finder sorts).
    func cards() -> [WalletCard]
    /// Remembers a card a payment came from; a card already known stays as it is.
    func record(cardName: String)
    /// Sends the card's payments to `accountId`; `nil` follows the default account again.
    func assign(
        accountId: String?,
        toCard cardName: String
    )
    /// The account assigned to the card, if it still exists. An assignment to an account that is
    /// gone is cleared, so the card follows the default account from then on.
    func assignedAccountId(
        forCard cardName: String,
        existingAccountIds: Set<String>
    ) -> String?
}
