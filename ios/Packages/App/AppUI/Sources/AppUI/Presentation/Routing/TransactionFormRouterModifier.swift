import Assets
import CoreDomain
import CoreUI
import SwiftUI
import TransactionsApi

/// Routes the plain add/edit/copy/draft transaction form's pickers. The category and
/// account selection screens are resolved from `AddTransactionActions` values pushed by
/// the form, and wired to the form's `TransactionFormContext` for the selection callback.
struct TransactionFormRouterModifier: ViewModifier {
    // MARK: - Constructors

    init(
        path: Binding<NavigationPath>,
        context: TransactionFormContext
    ) {
        _path = path
        self.context = context
    }

    // MARK: - Public Methods

    func body(content: Content) -> some View {
        content
            .actionHandler { action in
                // The split request opens no screen; every other form action is a pushed picker.
                // Tap analytics come from `ViewActionAnalyticsMapper`.
                if action is SplitTransactionActions {
                    context.beginSplit()
                } else {
                    path.append(action)
                }
            }
            .navigationDestination(for: AddTransactionActions.self) { action in
                switch action {
                case .selectCategory(let categoryType):
                    pickerScreens.categorySelectionScreen(
                        title: Strings.Common.category,
                        filteredBy: categoryType,
                        shortcutType: categoryType
                    ) { id in
                        context.setCategory(categoryId: id)
                        path.removeLastIfPresent()
                    }
                case .selectFromAccount:
                    pickerScreens.selectAccountScreen(title: Strings.Common.account) { id in
                        context.setFromAccountId(accountId: id)
                    }
                case .selectToAccount:
                    pickerScreens.selectAccountScreen(title: Strings.Common.toAccount) { id in
                        context.setToAccountId(accountId: id)
                    }
                }
            }
    }

    // MARK: - Private Variables

    @Binding private var path: NavigationPath

    private let context: TransactionFormContext

    private var pickerScreens: FormPickerScreens { FormPickerScreens(path: $path) }
}

extension View {
    func transactionFormRouter(path: Binding<NavigationPath>, context: TransactionFormContext) -> some View {
        modifier(TransactionFormRouterModifier(path: path, context: context))
    }
}
