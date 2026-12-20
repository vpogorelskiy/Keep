import CoreUtilities
import FactoryKit
import Foundation
import StorageApi

/// What the developer tools need from other modules; Integration supplies it.
@MainActor
public protocol DevToolsDeps {
    /// Fixture rules' due days become drafts right away instead of at the next trigger.
    func generateRecurringOccurrences() async
    /// Tries opening the space file again.
    func retryDocumentOpen() async
}

#if ALLOW_IAP_BYPASS
private struct ContainerDocumentRecoveryDevToolsDeps: DocumentRecoveryDevToolsDeps {
    var cloudSharing: CloudSharingConfigurable { Container.shared.cloudSharingStorage() }
    var failureSimulator: DocumentFailureSimulating? { Container.shared.cloudSharingStorage() as? DocumentFailureSimulating }
    var documentRecovery: DocumentRecovering { Container.shared.documentRecovery() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }

    func retryDocumentOpen() async {
        await Container.shared.devToolsDeps().retryDocumentOpen()
    }
}

private struct ContainerDevDataStoreInspectorDeps: DevDataStoreInspectorDeps {
    var syncableStorage: SyncableStorageProtocol { Container.shared.syncableStorage() }
    var documentDiagnostics: DocumentDiagnosticsProviding { Container.shared.documentDiagnostics() }
    var localStoreDiagnostics: LocalStoreDiagnosticsProviding { Container.shared.localStoreDiagnostics() }
}
#endif

public extension Container {
    /// Integration registers it in `autoRegister()`; tests register a mock.
    var devToolsDeps: Factory<any DevToolsDeps> {
        self {
            fatalError("'devToolsDeps' is not registered: Integration registers it; tests register a mock")
        }
        .singleton
    }

    var fixtureLoader: Factory<FixtureLoading> {
        self {
            let generateRecurringOccurrences: () async -> Void = { @MainActor in
                await Container.shared.devToolsDeps().generateRecurringOccurrences()
            }
            return FixtureLoader(
                accountRepository: self.accountRepository(),
                categoryRepository: self.categoryRepository(),
                transactionRepository: self.transactionRepository(),
                favoriteRepository: self.favoriteRepository(),
                tagRepository: self.tagRepository(),
                recurringRuleRepository: self.recurringRuleRepository(),
                draftRepository: self.draftRepository(),
                budgetLineRepository: self.budgetLineRepository(),
                merchantCategoryRepository: self.merchantCategoryRepository(),
                documentStorage: self.syncableStorage(),
                generateRecurringOccurrences: generateRecurringOccurrences
            )
        }
    }
}

extension Container {
    var randomTransactionsGenerator: Factory<RandomTransactionsGenerating> {
        self {
            RandomTransactionsGenerator(
                accountRepository: self.accountRepository(),
                categoryRepository: self.categoryRepository(),
                transactionRepository: self.transactionRepository(),
                tagRepository: self.tagRepository()
            )
        }
    }

    #if ALLOW_IAP_BYPASS
    var documentRecoveryDevTools: Factory<DocumentRecoveryDevTools> {
        self { MainActor.assumeIsolated { DocumentRecoveryDevTools(deps: ContainerDocumentRecoveryDevToolsDeps()) } }
            .singleton
    }

    var devDataStoreInspector: Factory<DevDataStoreInspector> {
        self { MainActor.assumeIsolated { DevDataStoreInspector(deps: ContainerDevDataStoreInspectorDeps()) } }
            .singleton
    }
    #endif

    var devAddTransactionsViewModel: Factory<DevAddTransactionsViewModel> {
        self {
            MainActor.assumeIsolated {
                DevAddTransactionsViewModel(
                    generator: self.randomTransactionsGenerator(),
                    fixtureLoader: self.fixtureLoader()
                )
            }
        }
    }
}
