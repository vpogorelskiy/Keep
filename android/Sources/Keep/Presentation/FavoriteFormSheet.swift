import Analytics
import Assets
import CoreDomain
import CoreUI
import FactoryKit
import FavoritesApi
import SwiftUI

/// A favorite form to present: built when its action arrives and kept while its sheet is open.
///
/// The factory returns the form's view and the context the pickers write to. Both belong to the same form, so
/// they are made once, not in a view's `body`.
struct PresentedFavoriteForm: Identifiable {
    // MARK: - Public Variables

    let id = UUID()
    let title: String
    let form: FavoriteFormViewResult
    /// The screen reported when the sheet closes.
    let analyticsScreen: AnalyticsScreen

    // MARK: - Public Methods

    static func new() -> PresentedFavoriteForm {
        PresentedFavoriteForm(title: Strings.Common.newFavorite, form: factory.buildAddFavoriteView(), analyticsScreen: .addFavorite)
    }

    static func fromTransaction(id: String) -> PresentedFavoriteForm {
        PresentedFavoriteForm(
            title: Strings.Common.newFavorite,
            form: factory.buildAddFavoriteView(transactionId: id),
            analyticsScreen: .addFavorite
        )
    }

    static func edit(favoriteId: String) -> PresentedFavoriteForm {
        PresentedFavoriteForm(
            title: ShellStrings.editFavorite,
            form: factory.buildEditFavoriteView(favoriteId: favoriteId),
            analyticsScreen: .editFavorite
        )
    }

    // MARK: - Private Variables

    private static var factory: FavoritesViewsFactory {
        Container.shared.favoritesViewsFactory()
    }
}

/// The sheet of a favorite form, with the pickers it pushes.
///
/// Android's counterpart of AppUI's `FavoriteFormHost` and `FavoriteFormRouterModifier`.
struct FavoriteFormSheet: View {
    // MARK: - Public Variables

    let presented: PresentedFavoriteForm

    // MARK: - UI Structure

    var body: some View {
        BaseNavigationScreen(leadingButtonStyle: .close) { path in
            presented.form.view
                .navigationTitle(presented.title)
                .actionHandler { action in
                    guard let action = action as? AddFavoriteActions else { return }
                    path.wrappedValue.append(action)
                }
                .navigationDestination(for: AddFavoriteActions.self) { action in
                    destination(for: action, path: path)
                }
                .accountsRouter(path: path)
        }
        .presentationDetents([.large])
    }
}

// MARK: - Private Methods

private extension FavoriteFormSheet {
    @ViewBuilder
    func destination(
        for action: AddFavoriteActions,
        path: Binding<NavigationPath>
    ) -> some View {
        let context = presented.form.context
        switch action {
        case .selectCategory:
            // A transfer has no category button, so the fallback is never picked from.
            CategoryPickerScreen(type: context.currentTransactionType.categoryType ?? context.newCategoryShortcutType) { id in
                context.setCategory(categoryId: id)
                path.wrappedValue.removeLastIfPresent()
            }
        case .selectFromAccount:
            AccountPickerScreen(title: Strings.Common.account, path: path) { id in
                context.setFromAccountId(accountId: id)
                path.wrappedValue.removeLastIfPresent()
            }
        case .selectToAccount:
            AccountPickerScreen(title: Strings.Common.favoriteToAccount, path: path) { id in
                context.setToAccountId(accountId: id)
                path.wrappedValue.removeLastIfPresent()
            }
        }
    }
}
