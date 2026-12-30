import Foundation

/// Type of spending category (income vs expense lists and pickers).
public enum CategoryType: String, Codable, CaseIterable {
    case income
    case expense

    public var transactionType: TransactionType {
        switch self {
        case .income: return .income
        case .expense: return .expense
        }
    }
}
