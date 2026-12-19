import Assets
import Foundation

/// Why a category deletion or its Undo stopped. Carries the text shown to the user; storage errors
/// have no user-facing wording, so callers fall back to a message for the operation.
enum CategoryDeletionFailure: Error {
    case categoryMissing
    case invalidDestination
    case operationInProgress
    /// A transaction still linked to the deleted categories after the move. Nothing was deleted.
    case transactionsChanged
    /// The operation failed and undoing its partial work failed too.
    case recoveryFailed(original: Error, recovery: Error)

    // MARK: - Public Variables

    var userMessage: String {
        switch self {
        case .categoryMissing: Strings.Categories.deleteErrorMissing
        case .invalidDestination: Strings.Categories.deleteErrorInvalidDestination
        case .operationInProgress: Strings.Categories.deleteErrorBusy
        case .transactionsChanged: Strings.Categories.deleteErrorTransactionsChanged
        case .recoveryFailed: Strings.Categories.deleteErrorRecovery
        }
    }

    // MARK: - Public Methods

    static func userMessage(for error: Error, fallback: String) -> String {
        (error as? CategoryDeletionFailure)?.userMessage ?? fallback
    }
}
