import Foundation

/// Type of transaction.
public enum TransactionType: String, Codable, CaseIterable {
    case expense
    case income
    case transfer

    /// Maps to category type for filtering; `nil` for transfers.
    public var categoryType: CategoryType? {
        switch self {
        case .expense: return .expense
        case .income: return .income
        case .transfer: return nil
        }
    }
}
