import Foundation

/// The category Keep fills in for the next Apple Pay payment at a merchant, learned when the user
/// confirms a payment's draft (ADR 0053). Stored in the shared document, so everyone in
/// the Space shares it.
///
/// The id is deterministic (`MerchantKey.id(for:)`), so two devices that learn the same merchant
/// offline write the same entity. A mapping whose category no longer exists reads as no mapping; it
/// isn't cleaned up, so undoing the category's delete brings it back.
public struct MerchantCategory: Identifiable, Codable, Hashable, Sendable {
    // MARK: - Public Variables

    public let id: String
    /// The merchant as Wallet sent it in the last confirmation, shown on the Merchants screen.
    public var merchant: String
    public var categoryId: String

    // MARK: - Constructors

    public init(
        id: String,
        merchant: String,
        categoryId: String
    ) {
        self.id = id
        self.merchant = merchant
        self.categoryId = categoryId
    }

    /// The mapping for `merchant`, under its `MerchantKey` id; nil when the merchant is empty after
    /// normalization.
    public init?(
        merchant: String,
        categoryId: String
    ) {
        guard let id = MerchantKey.id(for: merchant) else { return nil }
        self.init(id: id, merchant: merchant, categoryId: categoryId)
    }
}
