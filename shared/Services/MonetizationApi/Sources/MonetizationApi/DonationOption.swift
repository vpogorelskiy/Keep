import Foundation

/// One donation the store offers, with its real price.
///
/// A plain value rather than StoreKit's `Product`, which can't be created outside StoreKit: this is
/// what lets the mock service and the tests serve options (ADR 0034, kept by ADR 0045).
public struct DonationOption: Equatable, Sendable, Identifiable {
    // MARK: - Public Variables

    public let id: DonationProductId
    /// The store's formatted price, e.g. "€9.99".
    public let displayPrice: String
    public let price: Decimal
    /// Formats amounts derived from `price` (the "€0.99 × n" total) in the store's currency and locale.
    public let priceFormatStyle: Decimal.FormatStyle.Currency

    // MARK: - Constructors

    public init(
        id: DonationProductId,
        displayPrice: String,
        price: Decimal,
        priceFormatStyle: Decimal.FormatStyle.Currency
    ) {
        self.id = id
        self.displayPrice = displayPrice
        self.price = price
        self.priceFormatStyle = priceFormatStyle
    }
}
