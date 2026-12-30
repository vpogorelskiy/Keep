import Foundation

public extension Decimal {
    /// The decimal a `Double` was written as (its shortest round-trip form), so `1.1` becomes
    /// exactly 1.1 rather than 1.100000000000000088…. Use for exchange rates and other quotes.
    init(shortest double: Double) {
        self = Decimal(string: String(double)) ?? Decimal(double)
    }

    /// Rounds to specified decimal places.
    func rounded(_ scale: Int = 2, _ roundingMode: NSDecimalNumber.RoundingMode = .plain) -> Decimal {
        var result = self
        var rounded = Decimal()
        NSDecimalRound(&rounded, &result, scale, roundingMode)
        return rounded
    }

    /// Converts to double.
    var doubleValue: Double {
        NSDecimalNumber(decimal: self).doubleValue
    }

    /// Absolute value.
    var abs: Decimal {
        self < 0 ? -self : self
    }

    /// Checks if zero.
    var isZero: Bool {
        self == 0
    }

    /// Checks if positive.
    var isPositive: Bool {
        self > 0
    }

    /// Checks if negative.
    var isNegative: Bool {
        self < 0
    }
}
