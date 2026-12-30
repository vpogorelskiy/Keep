import Analytics
import CategoriesApi
import CoreDomain
import FactoryKit
import Icons
import StorageApi

extension Container {
    // MARK: - View Factory

    public var categoriesViewsFactory: Factory<CategoriesViewsFactory> {
        self { CategoriesViewsFactoryImpl() }
            .shared
    }

    // MARK: - Use Cases

    public var getCategoriesUseCase: Factory<GetCategoriesUseCase> {
        self { GetCategoriesUseCaseImpl(repository: self.categoryRepository()) }
            .shared
    }

    public var observeCategoriesUseCase: Factory<ObserveCategoriesUseCase> {
        self { ObserveCategoriesUseCaseImpl(repository: self.categoryRepository()) }
            .shared
    }

    public var getTopLevelCategoriesUseCase: Factory<GetTopLevelCategoriesUseCase> {
        self { GetTopLevelCategoriesUseCaseImpl(repository: self.categoryRepository()) }.shared
    }

    public var getSubcategoriesUseCase: Factory<GetSubcategoriesUseCase> {
        self { GetSubcategoriesUseCaseImpl(repository: self.categoryRepository()) }
            .shared
    }

    public var createCategoryUseCase: Factory<CreateCategoryUseCase> {
        self { CreateCategoryUseCaseImpl(repository: self.categoryRepository()) }
            .shared
    }

    public var updateCategoryUseCase: Factory<UpdateCategoryUseCase> {
        self { UpdateCategoryUseCaseImpl(repository: self.categoryRepository()) }
            .shared
    }

    public var deleteCategoryUseCase: Factory<DeleteCategoryUseCase> {
        self { DeleteCategoryUseCaseImpl(repository: self.categoryRepository()) }
            .shared
    }

    /// Shared so that a deletion and its Undo never interleave (see `CategoryDeletionUseCaseImpl`).
    public var categoryDeletionUseCase: Factory<CategoryDeletionUseCase> {
        self {
            MainActor.assumeIsolated {
                CategoryDeletionUseCaseImpl(
                    deps: CategoryDeletionUseCaseDepsImpl(
                        categoryRepository: self.categoryRepository(),
                        transactionRepository: self.transactionRepository(),
                        budgetLineRepository: self.budgetLineRepository()
                    )
                )
            }
        }
        .shared
    }

    // MARK: - ViewModels

    public var categoriesViewModel: Factory<CategoriesViewModel> {
        self {
            CategoriesViewModel(
                observeCategoriesUseCase: self.observeCategoriesUseCase(),
                deleteCategoryUseCase: self.deleteCategoryUseCase(),
                userDefaultsStorage: self.userDefaultsStorage(),
                displayMode: .manage
            )
        }
    }

    public var filteredCategoriesViewModel: ParameterFactory<CategorySelectionListConfig, CategoriesViewModel> {
        self { config in
            CategoriesViewModel(
                observeCategoriesUseCase: self.observeCategoriesUseCase(),
                deleteCategoryUseCase: self.deleteCategoryUseCase(),
                userDefaultsStorage: self.userDefaultsStorage(),
                displayMode: .selection(
                    filter: config.filteredBy,
                    newCategoryShortcutType: config.newCategoryShortcutType,
                    excludedIds: config.excludedCategoryIds
                )
            )
        }
    }

    var categoryDeletionFeedback: Factory<CategoryDeletionFeedback> {
        self {
            MainActor.assumeIsolated {
                CategoryDeletionFeedback(
                    deps: CategoryDeletionFeedbackDepsImpl(
                        deletionUseCase: self.categoryDeletionUseCase(),
                        analytics: self.analyticsService()
                    )
                )
            }
        }
        .singleton
    }

    var categoryDeletionViewModel: ParameterFactory<String, CategoryDeletionViewModel> {
        self { categoryId in
            MainActor.assumeIsolated {
                CategoryDeletionViewModel(
                    deps: CategoryDeletionViewModelDepsImpl(
                        deletionUseCase: self.categoryDeletionUseCase(),
                        feedback: self.categoryDeletionFeedback(),
                        analytics: self.analyticsService()
                    ),
                    categoryId: categoryId
                )
            }
        }
    }

    public var newAddCategoryViewModel: ParameterFactory<CategoryType, AddCategoryViewModel> {
        self { prefillType in
            MainActor.assumeIsolated {
                AddCategoryViewModel(deps: self.addCategoryViewModelDeps, categoryId: nil, prefillType: prefillType)
            }
        }
    }

    public var editAddCategoryViewModel: ParameterFactory<String?, AddCategoryViewModel> {
        self { categoryId in
            MainActor.assumeIsolated {
                AddCategoryViewModel(deps: self.addCategoryViewModelDeps, categoryId: categoryId)
            }
        }
    }
}

// MARK: - Deps

private extension Container {
    var addCategoryViewModelDeps: AddCategoryViewModelDeps {
        AddCategoryViewModelDepsImpl(
            createCategoryUseCase: createCategoryUseCase(),
            updateCategoryUseCase: updateCategoryUseCase(),
            observeCategoriesUseCase: observeCategoriesUseCase(),
            recordIconUsageUseCase: recordIconUsageUseCase()
        )
    }
}

private struct AddCategoryViewModelDepsImpl: AddCategoryViewModelDeps {
    let createCategoryUseCase: CreateCategoryUseCase
    let updateCategoryUseCase: UpdateCategoryUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase
    let recordIconUsageUseCase: RecordIconUsageUseCase
}

private struct CategoryDeletionUseCaseDepsImpl: CategoryDeletionUseCaseImplDeps {
    let categoryRepository: CategoryRepository
    let transactionRepository: TransactionRepository
    let budgetLineRepository: BudgetLineRepository
}

private struct CategoryDeletionViewModelDepsImpl: CategoryDeletionViewModelDeps {
    let deletionUseCase: CategoryDeletionUseCase
    let feedback: CategoryDeletionFeedback
    let analytics: any AnalyticsService
}

private struct CategoryDeletionFeedbackDepsImpl: CategoryDeletionFeedbackDeps {
    let deletionUseCase: CategoryDeletionUseCase
    let analytics: any AnalyticsService
}
