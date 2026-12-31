import Analytics
import CoreDomain
import CoreUI
import CoreUtilities
import Export
import ExportApi
import FactoryKit
import Foundation
import StorageApi
import Transactions
import TransactionsApi

private struct ContainerExportViewsFactoryDeps: ExportViewsFactoryImplDeps {
    var importTransactionsUseCase: ImportTransactionsUseCase { Container.shared.importTransactionsUseCase() }
    var exportTransactionsUseCase: ExportTransactionsUseCase { Container.shared.exportTransactionsUseCase() }
    var exportExampleCSVUseCase: ExportExampleCSVUseCase { Container.shared.exportExampleCSVUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var uiTestImportFileURL: URL? { UITestLaunchConfigurator.importCSVFileURL }
    func formattedDay(_ date: Date) -> String { Container.shared.appDateFormatter().string(fromDay: date) }
}

private struct ContainerImportTransactionsUseCaseDeps: ImportTransactionsUseCaseImplDeps {
    var transactionRepository: TransactionRepository { Container.shared.transactionRepository() }
    var accountRepository: AccountRepository { Container.shared.accountRepository() }
    var categoryRepository: CategoryRepository { Container.shared.categoryRepository() }
    var saveGroupTransactionUseCase: any SaveGroupTransactionUseCase { Container.shared.saveGroupTransactionUseCase() }
    var defaultCurrencyCode: String { Container.shared.userDefaultsStorage().defaultCurrencyId }
}

extension Container {
    /// Registered here instead of in `Container+Export`.
    ///
    /// The implementation requires `saveGroupTransactionUseCase` from the Transactions main target, which Export
    /// may not import directly: only sibling API targets are allowed.
    var importTransactionsUseCase: Factory<ImportTransactionsUseCase> {
        self {
            ImportTransactionsUseCaseImpl(deps: ContainerImportTransactionsUseCaseDeps())
        }
        .shared
    }

    var exportViewsFactory: Factory<ExportViewsFactory> {
        self { MainActor.assumeIsolated { ExportViewsFactoryImpl(deps: ContainerExportViewsFactoryDeps()) } }.shared
    }
}
