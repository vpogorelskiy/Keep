import Foundation

/// Why a category can't be saved.
public enum CategoryError: LocalizedError {
    case invalidName
    case parentNotFound
    case circularReference

    public var errorDescription: String? {
        switch self {
        case .invalidName:
            return "Category name cannot be empty"
        case .parentNotFound:
            return "Parent category not found"
        case .circularReference:
            return "Cannot set a descendant category as parent"
        }
    }
}
