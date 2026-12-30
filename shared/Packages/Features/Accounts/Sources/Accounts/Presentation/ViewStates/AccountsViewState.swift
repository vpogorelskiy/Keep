import CoreDomain
import Foundation

/// View state for accounts list.
public enum AccountsViewState: Equatable {
    case idle
    case loading
    case loaded([Account])
    case error(String)

    public var accounts: [Account] {
        if case .loaded(let accounts) = self {
            return accounts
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
