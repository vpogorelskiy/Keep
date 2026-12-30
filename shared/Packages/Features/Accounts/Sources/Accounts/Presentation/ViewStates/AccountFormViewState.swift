import Foundation

/// View state for account form.
public enum AccountFormViewState: Equatable {
    case loadingAccount
    case editing
    case saving
    case deleting
    case saved
    case deleted
    case error(String)
}
