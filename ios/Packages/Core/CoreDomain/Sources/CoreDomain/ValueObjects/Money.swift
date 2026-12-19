import Foundation

/// Represents a monetary amount with its currency.
public struct Money: Hashable, Codable {
    // MARK: - Public Variables

    public let amount: Amount
    public let currencyCode: String

    // MARK: - Constructors

    public init(amount: Amount, currencyCode: String) {
        self.amount = amount
        self.currencyCode = currencyCode
    }

    // MARK: - Public Methods

    /// Converts to another currency using provided exchange rate.
    public func convert(to targetCurrency: String, rate: Double) -> Money {
        guard targetCurrency != currencyCode else { return self }
        return Money(amount: amount.converted(rate: rate), currencyCode: targetCurrency)
    }

    /// Adds two money amounts (must be same currency).
    public static func + (lhs: Money, rhs: Money) -> Money {
        precondition(lhs.currencyCode == rhs.currencyCode, "Cannot add money with different currencies")
        return Money(amount: lhs.amount + rhs.amount, currencyCode: lhs.currencyCode)
    }

    /// Subtract two money amounts (must be same currency).
    public static func - (lhs: Money, rhs: Money) -> Money {
        precondition(lhs.currencyCode == rhs.currencyCode, "Cannot subtract money with different currencies")
        return Money(amount: lhs.amount - rhs.amount, currencyCode: lhs.currencyCode)
    }
}

// MARK: - Comparable

extension Money: Comparable {
    public static func < (lhs: Money, rhs: Money) -> Bool {
        precondition(lhs.currencyCode == rhs.currencyCode, "Cannot compare money with different currencies")
        return lhs.amount < rhs.amount
    }
}
