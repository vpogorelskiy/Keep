import Foundation

/// Why an account can't be saved.
public enum AccountError: LocalizedError {
    case invalidName
    case invalidBalance

    public var errorDescription: String? {
        switch self {
        case .invalidName:
            return "Account name cannot be empty"
        case .invalidBalance:
            return "Initial balance must be positive"
        }
    }
}
