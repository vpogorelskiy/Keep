import AccountsApi
import Assets
import Categories
import CategoriesApi
import CoreDomain
import CoreUI
import FactoryKit
import SwiftUI
import TransactionsApi

extension View {
    /// Pushes the category and account pickers a transaction form asks for, and hands the choice to `context`.
    func transactionFormRouter(
        path: Binding<NavigationPath>,
        context: TransactionFormContext
    ) -> some View {
        modifier(TransactionFormRouterModifier(path: path, context: context))
    }
}

/// Android's counterpart of AppUI's modifier of the same name (ADR 0084).
struct TransactionFormRouterModifier: ViewModifier {
    // MARK: - Public Variables

    @Binding var path: NavigationPath
    let context: TransactionFormContext

    // MARK: - Public Methods

    func body(content: Content) -> some View {
        content
            .actionHandler { action in
                if action is SplitTransactionActions {
                    context.beginSplit()
                } else if let action = action as? AddTransactionActions {
                    path.append(action)
                }
            }
            .navigationDestination(for: AddTransactionActions.self) { action in
                destination(for: action)
            }
    }

    // MARK: - Private Methods

    @ViewBuilder
    private func destination(for action: AddTransactionActions) -> some View {
        switch action {
        case .selectCategory(let categoryType):
            CategoryPickerScreen(type: categoryType) { id in
                context.setCategory(categoryId: id)
                pop()
            }
        case .selectFromAccount:
            AccountPickerScreen(title: Strings.Common.account) { id in
                context.setFromAccountId(accountId: id)
                pop()
            }
        case .selectToAccount:
            AccountPickerScreen(title: Strings.Common.toAccount) { id in
                context.setToAccountId(accountId: id)
                pop()
            }
        }
    }

    /// A second tap while the picker closes must not pop an empty path.
    private func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }
}

/// The categories of a type; a tap picks one.
struct CategoryPickerScreen: View {
    // MARK: - Public Variables

    let type: CategoryType
    let onSelect: (String) -> Void

    // MARK: - UI Structure

    var body: some View {
        Container.shared.categoriesViewsFactory().buildCategorySelectionView(
            filteredBy: type,
            newCategoryShortcutType: type
        )
        .navigationTitle(Strings.Common.category)
        .navigationBarTitleDisplayMode(.inline)
        .actionHandler { action in
            guard case .selectCategory(let id) = action as? CategoriesActions else { return }
            onSelect(id)
        }
    }
}

/// The accounts; a tap picks one.
struct AccountPickerScreen: View {
    // MARK: - Public Variables

    let title: String
    let onSelect: (String) -> Void

    // MARK: - UI Structure

    var body: some View {
        Container.shared.accountsViewsFactory().buildAccountsListView(mode: .selection)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .actionHandler { action in
                guard case .selectAccount(let id) = action as? AccountsActions else { return }
                onSelect(id)
            }
    }
}

/// The category picker of the split sheets, which sit over the form: it brings its own navigation stack.
struct AndroidSplitCategoryPicker: SplitCategoryPickerProviding {
    func categoryPicker(
        type: CategoryType,
        onSelect: @escaping (String) -> Void
    ) -> AnyView {
        AnyView(
            BaseNavigationScreen(leadingButtonStyle: .close) { _ in
                CategoryPickerScreen(type: type, onSelect: onSelect)
            }
            .presentationDetents([.large])
        )
    }
}
