import Analytics
import CoreUI
import Foundation
import SwiftUI
import TransactionsApi

/// A transaction form to present: built when its action arrives and kept while its sheet is open.
///
/// The factory returns the form's view and the context the pickers write to. Both belong to the same form, so
/// they are made once, not in a view's `body`.
struct PresentedTransactionForm: Identifiable {
    let id = UUID()
    let form: TransactionFormViewResult
    /// The screen reported when the sheet closes. A copy is a new transaction.
    let analyticsScreen: AnalyticsScreen
}

/// The sheet of a transaction form, with the pickers it pushes.
struct TransactionFormSheet: View {
    // MARK: - Public Variables

    let form: TransactionFormViewResult

    // MARK: - UI Structure

    var body: some View {
        BaseNavigationScreen(leadingButtonStyle: .close) { path in
            form.view
                .transactionFormRouter(path: path, context: form.context)
        }
        .presentationDetents([.large])
    }
}
