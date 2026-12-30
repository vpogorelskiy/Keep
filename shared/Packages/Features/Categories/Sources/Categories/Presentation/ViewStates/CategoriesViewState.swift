import Foundation

/// View state for categories list.
public enum CategoriesViewState: Equatable {
    case idle
    case loading
    case loaded([CategorySectionViewModel])
    case error(String)

    public var categories: [CategorySectionViewModel] {
        if case .loaded(let categories) = self {
            return categories
        }
        return []
    }

    public var isLoading: Bool {
        if case .loading = self {
            return true
        }
        return false
    }

    public var errorMessage: String? {
        if case .error(let message) = self {
            return message
        }
        return nil
    }
}