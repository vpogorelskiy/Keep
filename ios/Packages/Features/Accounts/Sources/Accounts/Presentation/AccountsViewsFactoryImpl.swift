import AccountsApi
import CoreDomain
import FactoryKit
import SwiftUI

public final class AccountsViewsFactoryImpl: AccountsViewsFactory {
    /// The factory only passes these on to `AccountsViewModel`, so it takes the view model's Deps.
    public typealias Deps = AccountsViewModelDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func buildAccountsListView(mode: AccountsListMode) -> AnyView {
        let deps = deps
        // The screen owns its view model (`@StateObject`), so a re-render of the hosting view
        // doesn't replace it; the closure runs once per screen identity.
        let screen = MainActor.assumeIsolated {
            AccountsScreen(mode: mode, viewModel: AccountsViewModel(deps: deps))
        }
        return AnyView(screen)
    }

    public func buildHomeBalanceCardView() -> AnyView {
        let deps = deps
        let section = MainActor.assumeIsolated {
            HomeBalanceSection(viewModel: AccountsBalanceCardViewModel(deps: deps))
        }
        return AnyView(section)
    }

    public func buildAddAccountView() -> AccountFormViewResult {
        let analytics = deps.analytics
        let viewModel = MainActor.assumeIsolated { AddAccountViewModel(accountId: nil, analytics: analytics) }
        return AccountFormViewResult(view: AnyView(AddAccountScreen(viewModel: viewModel)), context: viewModel)
    }

    public func buildEditAccountView(accountId: String) -> AccountFormViewResult {
        let analytics = deps.analytics
        let viewModel = MainActor.assumeIsolated { AddAccountViewModel(accountId: accountId, analytics: analytics) }
        return AccountFormViewResult(view: AnyView(AddAccountScreen(viewModel: viewModel)), context: viewModel)
    }

    public func buildAccountTypePickerView(selectedType: AccountType) -> AnyView {
        let screen = MainActor.assumeIsolated { AccountTypePickerScreen(selectedType: selectedType) }
        return AnyView(screen)
    }

    // MARK: - Private Variables

    private let deps: Deps
}
