import AccountsApi
import Assets
import CoreUI
import CurrenciesApi
import FactoryKit
import SwiftUI

/// Routes the add/edit account form's pickers, wired to the form's `AccountFormContext`.
///
/// Type and currency are pushed from an `AddAccountActions` value, the icon picker is a sheet.
struct AccountFormRouterModifier: ViewModifier {
    init(path: Binding<NavigationPath>, context: AccountFormContext) {
        _path = path
        self.context = context
    }

    func body(content: Content) -> some View {
        content
            .iconPickerFormRouting(
                path: $path,
                isSelectIconAction: { ($0 as? AddAccountActions) == .selectIcon },
                makeRequest: { context.iconPickerRequest(recentIconIds: $0) },
                onConfirm: { context.setSelectedIcon($0) }
            )
            .navigationDestination(for: AddAccountActions.self) { action in
                switch action {
                case .selectType:
                    accountTypeSelectionScreen()
                case .selectCurrency:
                    currencySelectionScreen(selectedCurrencyId: context.currencyCode) { context.setCurrencyCode($0) }
                case .selectIcon:
                    // Never pushed: `iconPickerFormRouting` presents it as a sheet.
                    EmptyView()
                }
            }
    }

    // MARK: - Private Variables

    @Binding private var path: NavigationPath
    private let context: AccountFormContext

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}

// MARK: - Private Methods

private extension AccountFormRouterModifier {
    func accountTypeSelectionScreen() -> some View {
        deps.accountsViewsFactory.buildAccountTypePickerView(selectedType: context.selectedAccountType)
            .actionHandler { action in
                if case AccountTypePickerActions.select(let type) = action {
                    context.setAccountType(type)
                    path.removeLastIfPresent()
                }
            }
    }

    func currencySelectionScreen(
        selectedCurrencyId: String,
        onSelect: @escaping (String) -> Void
    ) -> some View {
        deps.currenciesViewsFactory.buildCurrencyPickerView(purpose: .accountCurrency(selectedCurrencyId: selectedCurrencyId))
            .actionHandler { action in
                if case CurrenciesActions.selectCurrency(let currency) = action {
                    onSelect(currency.id)
                    path.removeLastIfPresent()
                }
            }
    }
}

extension View {
    func accountFormRouter(path: Binding<NavigationPath>, context: AccountFormContext) -> some View {
        modifier(AccountFormRouterModifier(path: path, context: context))
    }
}
