import Foundation

/// How the accounts list groups its sections. The raw values are stored in UserDefaults
/// (`UserDefaultsKey.accountsGrouping`); an unknown value (written by a newer app) reads as
/// `.category`. Case order is the Group-by menu's option order.
enum AccountsGrouping: String, CaseIterable {
    /// Account kinds: Cash & Bank, Savings & Investments, Credit, Other.
    case category
    /// Account types in type-picker order: Cash, Bank account, Savings, ….
    case type
    /// One section per currency code, ordered alphabetically by code.
    case currency

    /// A stored raw value; never set (`nil`) and unknown values fall back to `.category`.
    init(storedValue: String?) {
        self = storedValue.flatMap(Self.init(rawValue:)) ?? .category
    }
}
