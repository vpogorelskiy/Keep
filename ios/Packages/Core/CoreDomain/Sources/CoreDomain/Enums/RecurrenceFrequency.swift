import Foundation

/// A stored `RecurrenceFrequency` or `RecurringRuleType` value this version doesn't know, kept as
/// stored. Only their `init(storedValue:)` makes one (after checking the known values), so
/// `.unsupported` never holds a supported value such as `"daily"`.
public struct UnknownStoredValue: Hashable, Sendable {
    // MARK: - Public Variables

    public let storedValue: String

    // MARK: - Constructors

    fileprivate init(_ storedValue: String) {
        self.storedValue = storedValue
    }
}

/// How often a recurring rule repeats, before its `interval` ("every 2 weeks" is `.weekly`, 2).
///
/// The raw values are stored in the synced document and the local store, so they never change. A value
/// this version doesn't know (written by a newer app) reads as `.unsupported` with the stored string
/// kept, so the rule still loads, round-trips unchanged and is simply not scheduled. `.unsupported` is
/// only made by `init(storedValue:)`, so a known value never ends up in it.
public enum RecurrenceFrequency: Hashable, Sendable {
    case daily
    case weekly
    case monthly
    case yearly
    case unsupported(UnknownStoredValue)

    // MARK: - Public Variables

    /// The frequencies this version schedules, in picker order.
    public static let supported: [RecurrenceFrequency] = [.daily, .weekly, .monthly, .yearly]

    public var storedValue: String {
        switch self {
        case .daily: Constants.daily
        case .weekly: Constants.weekly
        case .monthly: Constants.monthly
        case .yearly: Constants.yearly
        case .unsupported(let value): value.storedValue
        }
    }

    public var isSupported: Bool {
        if case .unsupported = self { return false }
        return true
    }

    // MARK: - Constructors

    public init(storedValue: String) {
        self = Self.supported.first { $0.storedValue == storedValue } ?? .unsupported(UnknownStoredValue(storedValue))
    }

    // MARK: - Constants

    private enum Constants {
        static let daily = "daily"
        static let weekly = "weekly"
        static let monthly = "monthly"
        static let yearly = "yearly"
    }
}

// MARK: - Codable

extension RecurrenceFrequency: Codable {
    public init(from decoder: Decoder) throws {
        self.init(storedValue: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(storedValue)
    }
}

/// What a recurring rule's occurrences are: expenses or incomes (rules have no transfers).
///
/// Stored like `TransactionType`'s raw values. A value this version doesn't know (a newer app, or a
/// `transfer` written by another platform) reads as `.unsupported` with the stored string kept, so the
/// rule loads and round-trips but isn't scheduled. `.unsupported` is only made by
/// `init(storedValue:)`, so a known value never ends up in it.
public enum RecurringRuleType: Hashable, Sendable {
    case expense
    case income
    case unsupported(UnknownStoredValue)

    // MARK: - Public Variables

    public static let supported: [RecurringRuleType] = [.expense, .income]

    public var storedValue: String {
        switch self {
        case .expense: TransactionType.expense.rawValue
        case .income: TransactionType.income.rawValue
        case .unsupported(let value): value.storedValue
        }
    }

    /// The type of the transactions the rule makes; nil when unsupported.
    public var transactionType: TransactionType? {
        switch self {
        case .expense: .expense
        case .income: .income
        case .unsupported: nil
        }
    }

    public var isSupported: Bool { transactionType != nil }

    // MARK: - Constructors

    public init(storedValue: String) {
        self = Self.supported.first { $0.storedValue == storedValue } ?? .unsupported(UnknownStoredValue(storedValue))
    }

    /// Nil for transfers, which can't repeat.
    public init?(transactionType: TransactionType) {
        switch transactionType {
        case .expense: self = .expense
        case .income: self = .income
        case .transfer: return nil
        }
    }
}

// MARK: - Codable

extension RecurringRuleType: Codable {
    public init(from decoder: Decoder) throws {
        self.init(storedValue: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(storedValue)
    }
}
