import AccountsApi
import BudgetsApi
import CoreDomain
import CoreUI
import FactoryKit
import FavoritesApi
import Observation
import SharedAccessApi
import SwiftUI
import TransactionsApi
import VoiceInputApi

/// The single sheet-host root shared by every form entry point.
///
/// `MainTabView` presents this from a single `UniversalDestination` so the forms
/// overlay the tab bar and keep their pickers on a `NavigationPath` of their own.
struct AppSheet: View {
    // MARK: - Constructors

    init(destination: SheetDestination) {
        self.destination = destination
    }

    // MARK: - Public Methods

    var body: some View {
        switch destination {
        case .transaction(let destination):
            BaseNavigationScreen(leadingButtonStyle: .close) { path in
                TransactionFormHost(
                    destination: destination,
                    path: path,
                    transactionsViewsFactory: deps.transactionsViewsFactory
                )
                // A different destination in the same sheet (a second `.add` with another prefill) is a new form.
                .id(destination)
                .categoriesRouter(path: path)
                .accountsRouter(path: path)
            }
        case .favorite(let destination):
            BaseNavigationScreen(leadingButtonStyle: .close) { path in
                FavoriteFormHost(
                    destination: destination,
                    path: path,
                    favoritesViewsFactory: deps.favoritesViewsFactory
                )
                .id(destination)
                .categoriesRouter(path: path)
                .accountsRouter(path: path)
            }
        case .account(let destination):
            BaseNavigationScreen(leadingButtonStyle: .close) { path in
                AccountFormHost(
                    destination: destination,
                    path: path,
                    accountsViewsFactory: deps.accountsViewsFactory
                )
                .id(destination)
            }
        case .budgetEditor:
            BudgetEditorSheetHost()
        case .voice:
            VoiceCaptureSheetHost()
        case .settings:
            SettingsSheet()
        case .incomingFile:
            deps.sharedAccessViewsFactory.buildIncomingFileSheet()
        }
    }

    // MARK: - Private Variables

    private let destination: SheetDestination

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}

// MARK: - Form content builders

/// Builds a transaction form once and keeps it while its sheet is presented. The factory makes the
/// form's view model and returns it twice: inside the view and as the context the router drives.
/// Building in `body` would make a new pair on every re-render, and the router could end up with a
/// view model the sheet no longer shows.
struct TransactionFormHost: View {
    // MARK: - Constructors

    init(
        destination: TransactionFormDestination,
        path: Binding<NavigationPath>,
        transactionsViewsFactory: TransactionsViewsFactory
    ) {
        _path = path
        _form = State(
            wrappedValue: TransactionFormHolder {
                TransactionFormHolder.build(destination: destination, factory: transactionsViewsFactory)
            }
        )
    }

    // MARK: - UI Structure

    var body: some View {
        form.result.view
            .transactionFormRouter(path: $path, context: form.result.context)
    }

    // MARK: - Private Variables

    @State private var form: TransactionFormHolder
    @Binding private var path: NavigationPath
}

/// The form a sheet presentation was built with; made once, when the sheet first shows it.
///
/// The host makes a holder on every `init` and `State` keeps the first, so the holder's `init` doesn't
/// call the factory.
@MainActor
@Observable
final class TransactionFormHolder {
    // MARK: - Public Variables

    var result: TransactionFormViewResult {
        if let built {
            return built
        }
        let result = build()
        built = result
        return result
    }

    // MARK: - Constructors

    init(build: @escaping () -> TransactionFormViewResult) {
        self.build = build
    }

    // MARK: - Public Methods

    /// Resolves a transaction form destination to the factory-built form.
    static func build(
        destination: TransactionFormDestination,
        factory: TransactionsViewsFactory
    ) -> TransactionFormViewResult {
        switch destination {
        case .add(let prefill):
            factory.buildAddTransactionView(prefill: prefill ?? AddTransactionPrefill())
        case .edit(let id), .editGroup(let id):
            // An edited split: the form loads the children and opens in split mode with its own title.
            factory.buildEditTransactionView(transactionId: id)
        case .editDraft(let id):
            factory.buildEditDraftTransactionView(transactionId: id)
        case .copy(let id):
            factory.buildCopyTransactionView(copyFromTransactionId: id)
        }
    }

    // MARK: - Private Variables

    @ObservationIgnored private var built: TransactionFormViewResult?
    private let build: () -> TransactionFormViewResult
}

// MARK: - Voice input

/// The voice sheet. It closes itself on cancel; a result replaces it with the prefilled
/// Add Transaction sheet, as a separate transition.
private struct VoiceCaptureSheetHost: View {
    // MARK: - UI Structure

    var body: some View {
        deps.voiceInputViewsFactory.buildVoiceCaptureView()
            .actionHandler { someAction in
                guard let action = someAction as? VoiceInputActions else { return }
                switch action {
                case .close:
                    dismiss()
                case .openTransaction(let prefill):
                    presentSheet(.transaction(destination: .add(prefill: prefill)))
                }
            }
    }

    // MARK: - Private Variables

    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.sheetPresenter)
    private var presentSheet

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}
