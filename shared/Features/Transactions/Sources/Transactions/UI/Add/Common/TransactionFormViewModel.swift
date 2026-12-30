import CoreDomain
import CoreUI
import Foundation

/// What the sheet needs from the form it shows, plain or split.
///
/// That is the form's Save button, its error alert and the account picked on the router's screen.
/// Everything else is between a form's view and its view model.
@MainActor
protocol TransactionFormViewModel: AnyObject {
    var type: TransactionType { get }
    var saveTitle: String { get }
    /// The form is valid and not being saved.
    var canSave: Bool { get }
    var error: String? { get }

    func selectAccount(accountId: String?)
    /// Returns whether it was saved; if not, `error` says why.
    func save() async -> Bool
    func dismissError()
}

/// An amount with its account, as the amount cards show it.
struct AccountAmount {
    /// The amount as typed ("12.5").
    let value: String
    let account: SelectionRowViewModel.State
    let currency: String
}
