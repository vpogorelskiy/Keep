import AccountsApi
import Analytics
import Assets
import BudgetsApi
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import Favorites
import FavoritesApi
import SwiftUI

/// The Home tab: Favorites, This month and Balance, with what they open.
///
/// Android's counterpart of AppUI's `HomeScreen` and the routers around it.
struct HomeTab: View {
    // MARK: - Public Variables

    let onOpenBudget: () -> Void
    /// Opens the transaction form, filled in with the values given.
    let onAddTransaction: (AddTransactionPrefill?) -> Void

    // MARK: - UI Structure

    var body: some View {
        AndroidTabScreen(path: $path) {
            ScrollView {
                // No spacing here: a hidden section takes no room, and visible ones add their own top gap.
                VStack(alignment: .leading, spacing: 0) {
                    HomeFavoritesSection(viewModel: FavoritesViewModel(deps: AndroidFavoritesDeps()))
                    Container.shared.budgetsViewsFactory().buildHomeMonthCardView()
                    Container.shared.accountsViewsFactory().buildHomeBalanceCardView()
                }
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.xs)
                .padding(.bottom, Spacing.xl)
            }
            .background(AppColors.Background.grouped)
            .navigationTitle(ShellStrings.home)
            .actionHandler(handle)
            .navigationDestination(for: HomeDestination.self) { destination in
                switch destination {
                case .allFavorites:
                    FavoritesScreen(viewModel: FavoritesViewModel(deps: AndroidFavoritesDeps()))
                        .actionHandler(handle)
                case .accounts:
                    AccountsListScreen { sheet = .accountForm($0) }
                }
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .budgetEditor:
                BudgetEditorSheet()
                    .sheetEdgeBackground()
            case .accountForm(let destination):
                AccountFormSheet(destination: destination)
                    .sheetEdgeBackground()
            case .favoriteForm:
                // TODO(KEEP-202): show the favorite form.
                PlaceholderScreen(title: Strings.Common.newFavorite, icon: Icons.Favorites.heart)
            }
        }
    }

    // MARK: - Private Variables

    @State private var path = NavigationPath()
    @State private var sheet: HomeSheet?
    @Environment(\.toastPresenter) private var toastPresenter
}

// MARK: - Private Methods

private extension HomeTab {
    func handle(_ action: any ViewAction) {
        switch action {
        case let action as FavoritesActions: handle(action)
        case let action as BudgetsActions: handle(action)
        case let action as AccountsActions: handle(action)
        default: sharedCodeLogger.error("[HomeTab] unhandled action: \(String(describing: action.id))")
        }
    }

    func handle(_ action: FavoritesActions) {
        switch action {
        case .addTransaction:
            onAddTransaction(nil)
        case let .tapFavorite(id):
            Task { await openTransactionForm(favoriteId: id) }
        case .addFavorite, .editFavorite:
            sheet = .favoriteForm
        case .showAllFavorites:
            path.append(HomeDestination.allFavorites)
        }
    }

    /// Opens the transaction form filled in from the favorite, or says that it couldn't: the favorite is gone or
    /// can't be read. Same as AppUI's `FavoriteTapResolver` and its router.
    func openTransactionForm(favoriteId: String) async {
        do {
            let favorites = try await Container.shared.getFavoritesUseCase().execute()
            if let favorite = favorites.first(where: { $0.id == favoriteId }) {
                onAddTransaction(AddTransactionPrefill(favorite: favorite))
                return
            }
            sharedCodeLogger.info("[HomeTab] favorite \(favoriteId) not found (deleted meanwhile)")
        } catch {
            sharedCodeLogger.error("[HomeTab] reading the favorites failed: \(error)")
            Container.shared.analyticsService()
                .trackError(layer: .presentation, error: error, entityType: .favorite, operation: .read)
        }
        toastPresenter(Toast(message: Strings.Common.transactionOpenFailed, icon: Icons.Transactions.loadFailed))
    }

    func handle(_ action: BudgetsActions) {
        switch action {
        case .openBudget:
            onOpenBudget()
        case .createPlan, .editPlan:
            sheet = .budgetEditor
        case .addCategories, .closeEditor:
            // Sent by the editor, which handles them itself.
            break
        }
    }

    func handle(_ action: AccountsActions) {
        switch action {
        case .showAccounts:
            path.append(HomeDestination.accounts)
        case .addAccount, .editAccount, .selectAccount:
            // Sent by the accounts list, which handles them itself.
            break
        }
    }
}

/// What Home pushes on its stack.
private enum HomeDestination: Hashable {
    case allFavorites
    case accounts
}

private enum HomeSheet: Identifiable {
    case budgetEditor
    case accountForm(AccountFormDestination)
    case favoriteForm

    // MARK: - Public Variables

    var id: String {
        switch self {
        case .budgetEditor: "budgetEditor"
        case .accountForm(let destination): destination.id
        case .favoriteForm: "favoriteForm"
        }
    }
}
