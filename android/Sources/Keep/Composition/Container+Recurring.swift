import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CoreDomain
import CoreUtilities
import FactoryKit
import Foundation
import Recurring
import RecurringApi
import StorageApi
import Tags
import TagsApi
import Transactions
import TransactionsApi

// Recurring wiring of Android's composition root (ADR 0084); iOS has Integration's `Container+Recurring`.
extension Container {
    /// One runner, so every generator call is serialized with the others.
    var recurringOccurrencesRunner: Factory<RecurringOccurrencesRunner> {
        self { MainActor.assumeIsolated { RecurringOccurrencesRunner(deps: AndroidRecurringTransactionWriterDeps()) } }
            .singleton
    }

    var generateRecurringOccurrencesUseCase: Factory<GenerateRecurringOccurrencesUseCase> {
        self { MainActor.assumeIsolated { self.recurringOccurrencesRunner() } }
    }

    var saveTransactionWithRepeatUseCase: Factory<SaveTransactionWithRepeatUseCase> {
        self { SaveTransactionWithRepeatUseCaseImpl(deps: AndroidRecurringTransactionWriterDeps()) }.shared
    }

    var recurringViewsFactory: Factory<RecurringViewsFactory> {
        self { RecurringViewsFactoryImpl(deps: AndroidRecurringViewsFactoryDeps()) }.shared
    }

    /// Runs the occurrence generator on launch, foreground, day change and merges; started from
    /// `AndroidLaunchTasks.run()`.
    var recurringOccurrencesService: Factory<any RecurringOccurrencesRunning> {
        self {
            MainActor.assumeIsolated { RecurringOccurrencesService(deps: AndroidRecurringOccurrencesServiceDeps()) }
        }
        .singleton
    }
}

// MARK: - Deps

private struct AndroidRecurringViewsFactoryDeps: RecurringViewsFactoryImplDeps {
    // TODO(KEEP-150): schedule reminders on Android.
    let recurringReminders: (any RecurringRemindersScheduling)? = nil
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var tagsViewsFactory: TagsViewsFactory { Container.shared.tagsViewsFactory() }
    var recurringOccurrences: any RecurringOccurrencesRunning { Container.shared.recurringOccurrencesService() }
}

private struct AndroidRecurringTransactionWriterDeps:
    RecurringOccurrencesRunnerDeps,
    SaveTransactionWithRepeatUseCaseImplDeps {
    var recurringRuleRepository: RecurringRuleRepository { Container.shared.recurringRuleRepository() }
    var recurringReminderRepository: RecurringReminderRepository { Container.shared.recurringReminderRepository() }
    var draftRepository: DraftRepository { Container.shared.draftRepository() }
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var createTransactionUseCase: CreateTransactionUseCase { Container.shared.createTransactionUseCase() }
    var updateTransactionUseCase: UpdateTransactionUseCase { Container.shared.updateTransactionUseCase() }
    var clock: RecurringClock { SystemRecurringClock() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var currentUserName: String? { Container.shared.userDefaultsStorage().sharingUserName }
    var isDocumentAvailable: Bool { Container.shared.cloudSharingStorage().documentAvailability == .available }

    func isTransactionDeleted(id: String) async throws -> Bool {
        try await Container.shared.syncableStorage().isDeleted(collection: .transaction, id: id)
    }

    func accountIds() async throws -> Set<String> {
        Set(try await Container.shared.accountRepository().getAccounts().map(\.id))
    }

    func categoryIds() async throws -> Set<String> {
        Set(try await Container.shared.categoryRepository().getCategories().map(\.id))
    }
}

@MainActor
private struct AndroidRecurringOccurrencesServiceDeps: RecurringOccurrencesServiceDeps {
    var generateRecurringOccurrencesUseCase: GenerateRecurringOccurrencesUseCase {
        Container.shared.generateRecurringOccurrencesUseCase()
    }
    var notificationCenter: NotificationCenter { .default }

    func storeChanges() -> AsyncStream<DocumentChanges> { Container.shared.localStoreHydrationService().storeChanges() }
    func willEnterForeground() -> AsyncStream<Void> { AndroidLaunchTasks.shared.resumptions() }

    func waitUntilStoreIsReady() async {
        await Container.shared.localStoreHydrationService().waitUntilHydratedOrUnavailable()
    }
}
