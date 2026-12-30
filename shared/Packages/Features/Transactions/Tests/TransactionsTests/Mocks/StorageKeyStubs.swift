import FactoryKit
import StorageApi

/// In-memory repositories for the StorageApi keys that the view models reach through use cases the
/// tests don't replace (`observeTransactionsUseCase`, `learnMerchantCategoryUseCase`, …). Only the app
/// registers the real repositories; an unregistered key stops the test.
enum StorageKeyStubs {
    static func register() {
        Container.shared.transactionRepository.register { MockTransactionRepository() }
        Container.shared.merchantCategoryRepository.register { FakeMerchantCategoryRepository() }
        Container.shared.draftRepository.register { FakeDraftRepository() }
        Container.shared.recurringRuleRepository.register { FakeRecurringRuleRepository() }
    }
}
