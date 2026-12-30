import BudgetsApi
import CoreDomain
import FactoryKit
import StorageApi

public extension Container {
    // MARK: - Use Cases

    var observeBudgetPlanUseCase: Factory<ObserveBudgetPlanUseCase> {
        self { ObserveBudgetPlanUseCaseImpl(repository: self.budgetLineRepository()) }
            .shared
    }

    var getBudgetPlanUseCase: Factory<GetBudgetPlanUseCase> {
        self { GetBudgetPlanUseCaseImpl(repository: self.budgetLineRepository()) }
            .shared
    }

    var saveBudgetPlanUseCase: Factory<SaveBudgetPlanUseCase> {
        self { SaveBudgetPlanUseCaseImpl(repository: self.budgetLineRepository()) }
            .shared
    }

    var deleteBudgetPlanUseCase: Factory<DeleteBudgetPlanUseCase> {
        self { DeleteBudgetPlanUseCaseImpl(repository: self.budgetLineRepository()) }
            .shared
    }
}
