import AccountsApi
import Analytics
import CoreDomain
import CoreUtilities
import CurrenciesApi
import FactoryKit
import IconPickerApi
import Icons
import SwiftUI

/// Services of other features the Accounts screens need: exchange rates for the net worth, and analytics for
/// failures. Integration supplies them.
public protocol AccountsViewsFactoryImplDeps {
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var analytics: any AnalyticsService { get }
}

/// Supplies the view models' deps from this module's container plus the factory's deps.
private struct ContainerAccountsViewModelDeps: AccountsViewModelDeps, AddAccountViewModelDeps {
    let external: AccountsViewsFactoryImplDeps

    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getAccountUseCase: GetAccountUseCase { Container.shared.getAccountUseCase() }
    var createAccountUseCase: CreateAccountUseCase { Container.shared.createAccountUseCase() }
    var deleteAccountUseCase: DeleteAccountUseCase { Container.shared.deleteAccountUseCase() }
    var recordIconUsageUseCase: RecordIconUsageUseCase { Container.shared.recordIconUsageUseCase() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { external.observeCurrenciesUseCase }
    var getCurrenciesUseCase: GetCurrenciesUseCase { external.getCurrenciesUseCase }
    var analytics: any AnalyticsService { external.analytics }
}

public final class AccountsViewsFactoryImpl: AccountsViewsFactory {
    public typealias Deps = AccountsViewsFactoryImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func buildAccountsListView(mode: AccountsListMode) -> AnyView {
        let deps = viewModelDeps
        // The screen owns its view model (`@State`): a re-render of the hosting view builds another one,
        // and SwiftUI keeps the first.
        let screen = MainActor.assumeIsolated {
            AccountsScreen(mode: mode, viewModel: AccountsViewModel(deps: deps))
        }
        return AnyView(screen)
    }

    public func buildHomeBalanceCardView() -> AnyView {
        #if os(Android)
        // TODO(KEEP-145): Home's Balance section on Android.
        return AnyView(EmptyView())
        #else
        let deps = viewModelDeps
        let section = MainActor.assumeIsolated {
            HomeBalanceSection(viewModel: AccountsBalanceCardViewModel(deps: deps))
        }
        return AnyView(section)
        #endif
    }

    public func buildAddAccountView() -> AccountFormViewResult {
        formView(accountId: nil)
    }

    public func buildEditAccountView(accountId: String) -> AccountFormViewResult {
        formView(accountId: accountId)
    }

    public func buildAccountTypePickerView(selectedType: AccountType) -> AnyView {
        let screen = MainActor.assumeIsolated { AccountTypePickerScreen(selectedType: selectedType) }
        return AnyView(screen)
    }

    // MARK: - Private Variables

    private let deps: Deps

    private var viewModelDeps: ContainerAccountsViewModelDeps {
        ContainerAccountsViewModelDeps(external: deps)
    }
}

// MARK: - Private Methods

private extension AccountsViewsFactoryImpl {
    func formView(accountId: String?) -> AccountFormViewResult {
        let deps = viewModelDeps
        return MainActor.assumeIsolated {
            let viewModel = AddAccountViewModel(deps: deps, accountId: accountId)
            return AccountFormViewResult(view: AnyView(AddAccountScreen(viewModel: viewModel)), context: viewModel)
        }
    }
}
