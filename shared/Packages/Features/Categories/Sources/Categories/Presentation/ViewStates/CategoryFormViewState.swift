import Foundation

/// View state for category form.
public enum CategoryFormViewState: Equatable {
    case editing
    case saving
    case saved
    case error(String)

    public var isSaving: Bool {
        if case .saving = self {
            return true
        }
        return false
    }

    public var isSaved: Bool {
        if case .saved = self {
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
