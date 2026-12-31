import ExportApi
import FactoryKit
import StorageApi

extension Container {
    public var exportTransactionsUseCase: Factory<ExportTransactionsUseCase> {
        self {
            MainActor.assumeIsolated {
                ExportTransactionsUseCaseImpl(
                    transactionRepository: self.transactionRepository(),
                    accountRepository: self.accountRepository(),
                    categoryRepository: self.categoryRepository()
                )
            }
        }
        .shared
    }

    public var exportExampleCSVUseCase: Factory<ExportExampleCSVUseCase> {
        self { ExportExampleCSVUseCaseImpl() }
            .shared
    }

    // importTransactionsUseCase and exportViewsFactory are registered in Integration:
    // saveGroupTransactionUseCase is defined in Container+Transactions (Transactions main target),
    // which is not visible here — Export only imports sibling API targets.
}
