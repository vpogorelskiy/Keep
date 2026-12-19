import BudgetsApi
import CategoriesApi
import CoreUI
import SwiftUI

/// Everything the Budgets screens need from other features, supplied by Integration.
@MainActor
public protocol BudgetsViewsFactoryImplDeps: BudgetViewModelDeps, BudgetPlanEditorViewModelDeps {
    var getTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase { get }
}

public final class BudgetsViewsFactoryImpl: BudgetsViewsFactory {
    public typealias Deps = BudgetsViewsFactoryImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func buildBudgetView() -> AnyView {
        MainActor.assumeIsolated {
            AnyView(BudgetScreen(viewModel: BudgetViewModel(deps: deps)))
        }
    }

    public func buildHomeMonthCardView() -> AnyView {
        MainActor.assumeIsolated {
            AnyView(HomeMonthSection(viewModel: BudgetMonthCardViewModel(deps: deps)))
        }
    }

    public func buildPlanEditorView() -> BudgetPlanEditorViewResult {
        MainActor.assumeIsolated {
            let viewModel = BudgetPlanEditorViewModel(deps: deps)
            return BudgetPlanEditorViewResult(view: AnyView(BudgetPlanEditorScreen(viewModel: viewModel)), context: viewModel)
        }
    }

    public func buildCategoryPickerView(
        excludedCategoryIds: Set<String>,
        onDone: @escaping ([String]) -> Void
    ) -> AnyView {
        MainActor.assumeIsolated {
            let viewModel = BudgetCategoryPickerViewModel(
                getTopLevelCategoriesUseCase: deps.getTopLevelCategoriesUseCase,
                analytics: deps.analytics,
                excludedCategoryIds: excludedCategoryIds
            )
            return AnyView(BudgetCategoryPickerScreen(viewModel: viewModel, onDone: onDone))
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
}
