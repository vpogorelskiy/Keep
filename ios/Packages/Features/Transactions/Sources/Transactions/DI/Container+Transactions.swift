import Analytics
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import Foundation
import StorageApi
import TransactionsApi

extension Container {
    // MARK: - Use Cases

    public var getTransactionsUseCase: Factory<GetTransactionsUseCase> {
        self { GetTransactionsUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var getTransactionCountUseCase: Factory<GetTransactionCountUseCase> {
        self { GetTransactionCountUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var getTransactionSummaryUseCase: Factory<GetTransactionSummaryUseCase> {
        self { GetTransactionSummaryUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var getCategoryTotalsUseCase: Factory<GetCategoryTotalsUseCase> {
        self { GetCategoryTotalsUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var getAccountBalancesUseCase: Factory<GetAccountBalancesUseCase> {
        self { GetAccountBalancesUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var getTransactionDateBoundsUseCase: Factory<GetTransactionDateBoundsUseCase> {
        self { GetTransactionDateBoundsUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var observeTransactionsUseCase: Factory<ObserveTransactionsUseCase> {
        self { ObserveTransactionsUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var createTransactionUseCase: Factory<CreateTransactionUseCase> {
        self { CreateTransactionUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var updateTransactionUseCase: Factory<UpdateTransactionUseCase> {
        self { UpdateTransactionUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var deleteTransactionUseCase: Factory<DeleteTransactionUseCase> {
        self { DeleteTransactionUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var restoreTransactionsUseCase: Factory<RestoreTransactionsUseCase> {
        self { RestoreTransactionsUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    public var saveGroupTransactionUseCase: Factory<SaveGroupTransactionUseCase> {
        self { SaveGroupTransactionUseCaseImpl(repository: self.transactionRepository()) }
            .shared
    }

    // MARK: - Drafts (local-only, ADR 0037)

    public var getDraftsUseCase: Factory<GetDraftsUseCase> {
        self { GetDraftsUseCaseImpl(repository: self.draftRepository()) }
            .shared
    }

    public var saveDraftUseCase: Factory<SaveDraftUseCase> {
        self { SaveDraftUseCaseImpl(repository: self.draftRepository()) }
            .shared
    }

    /// A recurring draft's delete is a skip, so it also writes the rule.
    public var deleteDraftUseCase: Factory<DeleteDraftUseCase> {
        self { DeleteDraftUseCaseImpl(deps: TransactionsDeleteDraftDeps()) }
            .shared
    }

    public var observeDraftsUseCase: Factory<ObserveDraftsUseCase> {
        self { ObserveDraftsUseCaseImpl(repository: self.draftRepository()) }
            .shared
    }

    public var updatePendingDraftUseCase: Factory<UpdatePendingDraftUseCase> {
        self { UpdatePendingDraftUseCaseImpl(repository: self.draftRepository()) }
            .shared
    }

    public var confirmDraftUseCase: Factory<ConfirmDraftUseCase> {
        self { ConfirmDraftUseCaseImpl(deps: TransactionsConfirmDraftDeps()) }
            .shared
    }

    /// Apple Pay merchant → category, asked after a payment's draft is confirmed.
    public var learnMerchantCategoryUseCase: Factory<LearnMerchantCategoryUseCase> {
        self { LearnMerchantCategoryUseCaseImpl(repository: self.merchantCategoryRepository()) }
            .shared
    }
}

/// Deleting a recurring draft skips its day in the rule, so it writes drafts and rules.
private struct TransactionsDeleteDraftDeps: DeleteDraftUseCaseImplDeps {
    var draftRepository: DraftRepository { Container.shared.draftRepository() }
    var recurringRuleRepository: RecurringRuleRepository { Container.shared.recurringRuleRepository() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

/// Draft confirmation reads and writes transactions, drafts and, for a deleted occurrence id, the
/// rule's skipped days. It also asks the document about tombstones. All are registered in this module
/// or in Storage.
private struct TransactionsConfirmDraftDeps: ConfirmDraftUseCaseImplDeps {
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var createTransactionUseCase: CreateTransactionUseCase { Container.shared.createTransactionUseCase() }
    var updateTransactionUseCase: UpdateTransactionUseCase { Container.shared.updateTransactionUseCase() }
    var draftRepository: DraftRepository { Container.shared.draftRepository() }
    var recurringRuleRepository: RecurringRuleRepository { Container.shared.recurringRuleRepository() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }

    func isTransactionDeleted(id: String) async throws -> Bool {
        try await Container.shared.syncableStorage().isDeleted(collection: .transaction, id: id)
    }
}
