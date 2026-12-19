import AccountsApi
import CategoriesApi
import CoreDomain
import CoreUI
import CurrenciesApi
import OverviewApi
import SwiftUI
import TransactionsApi

/// Everything the Overview screens need; the view model reads the same use cases.
public protocol OverviewViewsFactoryImplDeps: OverviewViewModelDeps {
    /// A card another module shows at the top of the root Overview, under the period switcher (today the
    /// one-time support card, Monetization). It draws nothing while it has nothing to say.
    @MainActor
    func makeTopCard() -> AnyView
}

public final class OverviewViewsFactoryImpl: OverviewViewsFactory {
    public typealias Deps = OverviewViewsFactoryImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func buildOverviewView(
        parentCategoryId: String?,
        title: String?,
        initialSelectedPeriod: SelectedPeriod? = nil
    ) -> AnyView {
        MainActor.assumeIsolated {
            let viewModel = OverviewViewModel(
                deps: deps,
                parentCategoryId: parentCategoryId,
                initialSelectedPeriod: initialSelectedPeriod
            )
            return AnyView(OverviewScreen(
                viewModel: viewModel,
                screenTitle: title,
                topCard: parentCategoryId == nil ? deps.makeTopCard() : nil
            ))
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
}
