import Accounts
import AccountsApi
import Assets
import BudgetsApi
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
    let onAddTransaction: () -> Void

    // MARK: - UI Structure

    var body: some View {
        AndroidTabScreen(path: $path) {
            ScrollView {
                // No spacing here: a hidden section takes no room, and visible ones add their own top gap.
                VStack(alignment: .leading, spacing: 0) {
                    HomeFavoritesSection(viewModel: FavoritesViewModel(deps: AndroidFavoritesDeps()))
                    Container.shared.budgetsViewsFactory().buildHomeMonthCardView()
                    HomeBalanceSection(viewModel: AccountsBalanceCardViewModel(deps: AndroidAccountsDeps()))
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
                    // TODO(KEEP-146): show the accounts list.
                    PlaceholderScreen(title: Strings.Accounts.title, icon: Icons.Settings.accounts)
                }
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .budgetEditor:
                BudgetEditorSheet()
            case .favoriteForm:
                // TODO(KEEP-202): show the favorite form.
                PlaceholderScreen(title: Strings.Common.newFavorite, icon: Icons.Favorites.heart)
            }
        }
    }

    // MARK: - Private Variables

    @State private var path = NavigationPath()
    @State private var sheet: HomeSheet?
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
        case .addTransaction, .tapFavorite:
            // TODO(KEEP-144): fill the form in from the tapped favorite.
            onAddTransaction()
        case .addFavorite, .editFavorite:
            sheet = .favoriteForm
        case .showAllFavorites:
            path.append(HomeDestination.allFavorites)
        }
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
            // Sent by the accounts screens, which aren't on Android yet.
            break
        }
    }
}

/// What Home pushes on its stack.
private enum HomeDestination: Hashable {
    case allFavorites
    case accounts
}

private enum HomeSheet: String, Identifiable {
    case budgetEditor
    case favoriteForm

    var id: String { rawValue }
}
