import Assets
import CoreDomain
import CoreUI
import FavoritesApi
import SwiftUI

/// Routes the add/edit favorite form's pickers. The category/account/color selection
/// screens are resolved from `AddFavoriteActions` values pushed by the form, and wired to
/// the form's `FavoriteFormContext` for the selection callbacks.
struct FavoriteFormRouterModifier: ViewModifier {
    init(path: Binding<NavigationPath>, context: FavoriteFormContext) {
        _path = path
        self.context = context
    }

    func body(content: Content) -> some View {
        content
            .navigationActionHandler($path)
            .navigationDestination(for: AddFavoriteActions.self) { action in
                switch action {
                case .selectCategory:
                    pickerScreens.categorySelectionScreen(
                        title: Strings.Common.category,
                        filteredBy: context.currentTransactionType.categoryType,
                        shortcutType: context.newCategoryShortcutType
                    ) { id in
                        context.setCategory(categoryId: id)
                        path.removeLastIfPresent()
                    }
                case .selectFromAccount:
                    pickerScreens.selectAccountScreen(title: Strings.Common.account) { id in
                        context.setFromAccountId(accountId: id)
                    }
                case .selectToAccount:
                    pickerScreens.selectAccountScreen(title: Strings.Common.favoriteToAccount) { id in
                        context.setToAccountId(accountId: id)
                    }
                }
            }
    }

    @Binding private var path: NavigationPath
    private let context: FavoriteFormContext

    private var pickerScreens: FormPickerScreens { FormPickerScreens(path: $path) }
}

extension View {
    func favoriteFormRouter(path: Binding<NavigationPath>, context: FavoriteFormContext) -> some View {
        modifier(FavoriteFormRouterModifier(path: path, context: context))
    }
}