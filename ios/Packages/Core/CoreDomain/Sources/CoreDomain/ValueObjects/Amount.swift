import Foundation
#if canImport(os)
import os
#else
import Foundation
#endif

/// An exact monetary amount, stored as a whole number of ten-thousandths of a currency unit.
///
/// The scale is fixed and independent of the currency: 4 fraction digits cover every ISO 4217
/// currency (the most precise, CLF, uses 4), so the stored integer keeps its meaning when an
/// account's currency changes. Rounding to a currency's own precision happens at input and display.
/// `Int64` leaves room for ±9.2×10¹⁴ units. Arithmetic saturates at that limit instead of trapping.
///
/// Encodes as a plain integer (`rawValue`), so storage layers keep it as an integer column/scalar.
public struct Amount: Hashable, Sendable {
    // MARK: - Public Variables

    /// Number of fraction digits kept in storage.
    public static let scale = 4
    /// The largest magnitude accepted from user input, imports, voice and Siri. It is far below the
    /// `Int64` limit, so about 920 amounts of this size still add up without saturating.
    public static let maxInputMagnitude = Amount(rawValue: 1_000_000_000_000 * Constants.unit)

    /// The amount in ten-thousandths of a currency unit.
    public let rawValue: Int64

    /// The exact decimal value.
    public var decimal: Decimal {
        Decimal(rawValue) / Decimal(Constants.unit)
    }

    /// An approximate value for ratios, charts and APIs that need a `Double`. Never store it back.
    public var doubleValue: Double {
        Double(rawValue) / Double(Constants.unit)
    }

    public var isZero: Bool { rawValue == 0 }

    /// The absolute value. `Int64.min` has no positive counterpart, so it saturates to `Int64.max`.
    public var magnitude: Amount { Amount(rawValue: Int64(clamping: rawValue.magnitude)) }

    // MARK: - Constructors

    public init(rawValue: Int64) {
        self.rawValue = rawValue
    }

    /// Rounds `decimal` once to `fractionDigits` (capped at `scale`; half away from zero), e.g. to a
    /// currency's precision. Rounding the exact value directly avoids double rounding: 2.12345 to
    /// 3 digits is 2.123, but going through 4 digits first would give 2.124.
    /// Values outside the `Int64` range are clamped.
    public init(_ decimal: Decimal, fractionDigits: Int = Amount.scale) {
        var exact = decimal
        var rounded = Decimal()
        NSDecimalRound(&rounded, &exact, min(max(fractionDigits, 0), Self.scale), .plain)
        rounded *= Decimal(Constants.unit)
        if rounded >= Decimal(Int64.max) {
            rawValue = .max
        } else if rounded <= Decimal(Int64.min) {
            rawValue = .min
        } else {
            rawValue = NSDecimalNumber(decimal: rounded).int64Value
        }
    }

    /// Converts an approximate `Double` from an API boundary (Siri). The value goes through its
    /// shortest decimal representation, so `0.29` becomes exactly 0.29.
    /// Nil for non-finite values and magnitudes above `maxInputMagnitude`.
    public init?(approximately double: Double) {
        guard double.isFinite else { return nil }
        self.init(Self.shortestDecimal(double))
        guard magnitude <= Self.maxInputMagnitude else { return nil }
    }

    /// Parses a plain decimal string with `.` as the separator (`"12.5"`, `"-3"`, `".5"`), rounded
    /// once to `fractionDigits` (see `init(_:fractionDigits:)`).
    /// Returns nil for anything else, including trailing garbage that `Decimal(string:)` would ignore,
    /// and for magnitudes above `maxInputMagnitude`.
    public init?(string: String, fractionDigits: Int = Amount.scale) {
        let digits = string.first.map { "+-".contains($0) } == true ? string.dropFirst() : Substring(string)
        guard digits.contains(where: \.isASCIIDigit),
              digits.allSatisfy({ $0.isASCIIDigit || $0 == "." }),
              digits.filter({ $0 == "." }).count <= 1,
              let decimal = Decimal(string: string, locale: Locale(identifier: Constants.posixLocale))
        else { return nil }
        self.init(decimal, fractionDigits: fractionDigits)
        guard magnitude <= Self.maxInputMagnitude else { return nil }
    }

    // MARK: - Public Methods

    /// Rounds to `fractionDigits` (half away from zero), e.g. 0 for JPY or 3 for KWD.
    public func rounded(toFractionDigits fractionDigits: Int) -> Amount {
        guard fractionDigits < Self.scale else { return self }
        var value = decimal
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, max(fractionDigits, 0), .plain)
        return Amount(rounded)
    }

    /// Rounds to the precision of `currencyCode` (see `fractionDigits(currencyCode:)`).
    public func rounded(toCurrency currencyCode: String) -> Amount {
        rounded(toFractionDigits: Self.fractionDigits(currencyCode: currencyCode))
    }

    /// A plain, unlocalized string (`"12.50"`) for editable text fields and files, with exactly
    /// `fractionDigits` digits, or only the digits needed when nil (`"12.5"`).
    /// Use a currency formatter for display.
    public func plainString(fractionDigits: Int? = nil) -> String {
        let digits = min(max(fractionDigits ?? Self.scale, 0), Self.scale)
        // Rounds half away from zero on the magnitude, which can't overflow.
        let step = UInt64(Self.powerOfTen(Self.scale - digits))
        var units = rawValue.magnitude / step
        if rawValue.magnitude % step * 2 >= step { units += 1 }
        let unitsPerWhole = UInt64(Self.powerOfTen(digits))
        var fraction = digits > 0 ? String(units % unitsPerWhole) : ""
        fraction = String(repeating: "0", count: digits - fraction.count) + fraction
        if fractionDigits == nil {
            fraction = String(fraction.reversed().drop { $0 == "0" }.reversed())
        }
        let sign = rawValue < 0 && units > 0 ? "-" : ""
        return sign + String(units / unitsPerWhole) + (fraction.isEmpty ? "" : "." + fraction)
    }

    /// Number of fraction digits `currencyCode` uses (ISO 4217, via ICU): 0 for JPY, 2 for USD,
    /// 3 for KWD. It depends on the currency only, never on the locale. Unknown codes get 2; an
    /// empty code (currency not known yet) gets `scale`, so nothing is rounded away.
    public static func fractionDigits(currencyCode: String) -> Int {
        guard !currencyCode.isEmpty else { return scale }
        if let cached = fractionDigitsCache.withLock({ $0[currencyCode] }) { return cached }
        #if os(Android)
        // Foundation's `NumberFormatter` outside Apple platforms keeps 2 digits whatever the currency;
        // the format style asks ICU, so count what it prints.
        let style = Decimal.FormatStyle.Currency(code: currencyCode, locale: Locale(identifier: Constants.posixLocale))
        let parts = Decimal(1).formatted(style).split(separator: ".")
        let digits = min(parts.count == 2 ? parts[1].filter(\.isNumber).count : 0, scale)
        #else
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: Constants.posixLocale)
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        let digits = min(formatter.maximumFractionDigits, scale)
        #endif
        fractionDigitsCache.withLock { $0[currencyCode] = digits }
        return digits
    }

    /// Converts to another currency at `rate` (target units per source unit).
    public func converted(rate: Double) -> Amount {
        Amount(decimal * Self.shortestDecimal(rate))
    }

    /// Splits into `count` parts that differ by at most one raw unit and add up to exactly `self`.
    public func split(into count: Int) -> [Amount] {
        guard count > 0 else { return [] }
        let (quotient, remainder) = rawValue.quotientAndRemainder(dividingBy: Int64(count))
        let step: Int64 = remainder < 0 ? -1 : 1
        return (0..<count).map { index in
            Amount(rawValue: quotient + (Int64(index) < Swift.abs(remainder) ? step : 0))
        }
    }

    // MARK: - Private

    private static let fractionDigitsCache = OSAllocatedUnfairLock(initialState: [String: Int]())

    private static func powerOfTen(_ exponent: Int) -> Int64 {
        (0..<exponent).reduce(1) { result, _ in result * 10 }
    }

    /// The shortest decimal that round-trips to `double` (`0.29`, not 0.28999…).
    private static func shortestDecimal(_ double: Double) -> Decimal {
        Decimal(string: String(double)) ?? Decimal(double)
    }

    private enum Constants {
        static let unit = powerOfTen(scale)
        static let posixLocale = "en_US_POSIX"
    }
}

// MARK: - AdditiveArithmetic

extension Amount: AdditiveArithmetic {
    public static let zero = Amount(rawValue: 0)

    /// Saturates at the `Int64` limit instead of trapping, so a corrupt stored value can't crash
    /// every later balance update. Inputs are bounded by `maxInputMagnitude`, so real sums never get there.
    public static func + (lhs: Amount, rhs: Amount) -> Amount {
        let (sum, overflow) = lhs.rawValue.addingReportingOverflow(rhs.rawValue)
        guard overflow else { return Amount(rawValue: sum) }
        return Amount(rawValue: rhs.rawValue > 0 ? .max : .min)
    }

    public static func - (lhs: Amount, rhs: Amount) -> Amount {
        let (difference, overflow) = lhs.rawValue.subtractingReportingOverflow(rhs.rawValue)
        guard overflow else { return Amount(rawValue: difference) }
        return Amount(rawValue: rhs.rawValue < 0 ? .max : .min)
    }

    public static prefix func - (operand: Amount) -> Amount {
        .zero - operand
    }
}

// MARK: - Comparable

extension Amount: Comparable {
    public static func < (lhs: Amount, rhs: Amount) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

// MARK: - Literals

/// Literals are rounded to `scale` digits, so `0.1` is exactly 0.1. Only use them for constants:
/// computed values must go through `init(_: Decimal)`.
extension Amount: ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral {
    public init(integerLiteral value: Int64) {
        self.init(rawValue: value * Constants.unit)
    }

    public init(floatLiteral value: Double) {
        self.init(Self.shortestDecimal(value))
    }
}

// MARK: - Codable

extension Amount: Codable {
    public init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(Int64.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

// MARK: - CustomStringConvertible

extension Amount: CustomStringConvertible {
    /// The plain decimal value (`"12.5"`), for logs and debugging, not for display.
    public var description: String { "\(decimal)" }
}

// MARK: - Character

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}

// MARK: - Sequence

extension Sequence where Element == Amount {
    public func sum() -> Amount {
        reduce(.zero, +)
    }
}

#if !canImport(os)
/// Android stand-in for `os.OSAllocatedUnfairLock`, with the part of its API used above.
private final class OSAllocatedUnfairLock<State>: @unchecked Sendable {
    // MARK: - Constructors

    init(initialState: State) {
        state = initialState
    }

    // MARK: - Public Methods

    func withLock<Result>(_ body: (inout State) -> Result) -> Result {
        lock.lock()
        defer { lock.unlock() }
        return body(&state)
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private var state: State
}
#endif
