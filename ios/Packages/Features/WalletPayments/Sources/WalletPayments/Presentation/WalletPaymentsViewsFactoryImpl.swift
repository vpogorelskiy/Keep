import SwiftUI
import WalletPaymentsApi

/// What Settings › Apple Pay and its Merchants screen need from other modules, supplied by Integration.
@MainActor
public protocol WalletPaymentsViewsFactoryImplDeps: ApplePaySetupViewModelDeps, MerchantCategoriesViewModelDeps {}

public final class WalletPaymentsViewsFactoryImpl: WalletPaymentsViewsFactory {
    public typealias Deps = WalletPaymentsViewsFactoryImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - WalletPaymentsViewsFactory

    @MainActor
    public func buildApplePaySetupView() -> AnyView {
        AnyView(ApplePaySetupScreen(viewModel: ApplePaySetupViewModel(deps: deps)))
    }

    /// The router keeps the result for the screen's life: its view model is also the picker's context.
    @MainActor
    public func buildMerchantCategoriesView() -> MerchantCategoriesViewResult {
        let viewModel = MerchantCategoriesViewModel(deps: deps)
        return MerchantCategoriesViewResult(
            view: AnyView(MerchantCategoriesScreen(viewModel: viewModel)),
            context: viewModel
        )
    }

    // MARK: - Private Variables

    private let deps: Deps
}
