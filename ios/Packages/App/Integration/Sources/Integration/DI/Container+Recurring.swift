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
import TagsApi
import Transactions
import TransactionsApi
import VoiceInput

private struct ContainerRecurringViewsFactoryDeps: RecurringViewsFactoryImplDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var tagsViewsFactory: TagsViewsFactory { Container.shared.tagsViewsFactory() }
    var recurringOccurrences: any RecurringOccurrencesRunning { Container.shared.recurringOccurrencesService() }
    var recurringReminders: (any RecurringRemindersScheduling)? { Container.shared.recurringReminderScheduler() }
}

/// The generator and Save with Repeat write rules, drafts and transactions (through Transactions' use
/// cases), and check accounts, categories and tombstones in the store.
private struct ContainerRecurringTransactionWriterDeps:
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

/// The generator's triggers need the hydration service (built here) besides the occurrence runner
/// (`recurringOccurrencesRunner`, Recurring).
@MainActor
private struct ContainerRecurringOccurrencesServiceDeps: RecurringOccurrencesServiceDeps {
    var generateRecurringOccurrencesUseCase: GenerateRecurringOccurrencesUseCase {
        Container.shared.generateRecurringOccurrencesUseCase()
    }
    var notificationCenter: NotificationCenter { .default }

    func storeChanges() -> AsyncStream<DocumentChanges> { Container.shared.localStoreHydrationService().storeChanges() }
    func willEnterForeground() -> AsyncStream<Void> { AppLifecycleNotifications().willEnterForeground() }

    func waitUntilStoreIsReady() async {
        await Container.shared.localStoreHydrationService().waitUntilHydratedOrUnavailable()
    }
}

@MainActor
private struct ContainerRecurringReminderSchedulerDeps: RecurringReminderSchedulerDeps {
    var recurringRuleRepository: RecurringRuleRepository { Container.shared.recurringRuleRepository() }
    var recurringReminderRepository: RecurringReminderRepository { Container.shared.recurringReminderRepository() }
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var reminderNotificationCenter: RecurringReminderNotificationCentering { UserNotificationReminderCenter() }
    var notificationAuthorization: any NotificationAuthorizing { Container.shared.notificationAuthorization() }
    var clock: RecurringClock { SystemRecurringClock() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var notificationCenter: NotificationCenter { .default }

    func occurrencesRunCompletions() -> AsyncStream<RecurringOccurrencesReport> {
        Container.shared.recurringOccurrencesService().runCompletions()
    }
    func willEnterForeground() -> AsyncStream<Void> { AppLifecycleNotifications().willEnterForeground() }
    func significantTimeChanges() -> AsyncStream<Void> { AppLifecycleNotifications().significantTimeChanges() }

    func isTransactionDeleted(id: String) async throws -> Bool {
        try await Container.shared.syncableStorage().isDeleted(collection: .transaction, id: id)
    }

    func categories() async throws -> [SpendingCategory] {
        try await Container.shared.categoryRepository().getCategories()
    }
}

@MainActor
private struct ContainerResolveRecurringReminderDeps: ResolveRecurringReminderUseCaseImplDeps {
    var recurringOccurrences: any RecurringOccurrencesRunning { Container.shared.recurringOccurrencesService() }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { Container.shared.getRecurringRulesUseCase() }
    var getDraftsUseCase: GetDraftsUseCase { Container.shared.getDraftsUseCase() }
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var documentAvailability: DocumentAvailability { Container.shared.cloudSharingStorage().documentAvailability }
}

extension Container {
    /// One runner, so every generator call (each with its reconcile) is serialized with the others.
    ///
    /// Registered here: it writes transactions through Transactions' use cases.
    var recurringOccurrencesRunner: Factory<RecurringOccurrencesRunner> {
        self { MainActor.assumeIsolated { RecurringOccurrencesRunner(deps: ContainerRecurringTransactionWriterDeps()) } }
            .singleton
    }

    var generateRecurringOccurrencesUseCase: Factory<GenerateRecurringOccurrencesUseCase> {
        self { MainActor.assumeIsolated { self.recurringOccurrencesRunner() } }
    }

    /// Registered here: it saves the transaction through Transactions' use cases, then the rule.
    var saveTransactionWithRepeatUseCase: Factory<SaveTransactionWithRepeatUseCase> {
        self { SaveTransactionWithRepeatUseCaseImpl(deps: ContainerRecurringTransactionWriterDeps()) }
            .shared
    }

    /// Recurring screens and the Repeat sheet; registered here because they need accounts, categories
    /// and tags.
    var recurringViewsFactory: Factory<RecurringViewsFactory> {
        self { RecurringViewsFactoryImpl(deps: ContainerRecurringViewsFactoryDeps()) }.shared
    }

    /// Runs the occurrence generator on launch, foreground, day change and merges; started from
    /// `AppLaunchTasks.run()`. Registered here: it listens to the hydration service built in Integration.
    /// Its `runCompletions()` is the hook for rescheduling reminders.
    var recurringOccurrencesService: Factory<any RecurringOccurrencesRunning> {
        self {
            MainActor.assumeIsolated {
                RecurringOccurrencesService(deps: ContainerRecurringOccurrencesServiceDeps())
            }
        }
        .singleton
    }

    /// Due-day reminders of recurring rules; started from `AppLaunchTasks.run()`. Registered here: it
    /// reschedules after the generator runs (built in Integration) and shares VoiceInput's notification
    /// permission.
    var recurringReminderScheduler: Factory<any RecurringRemindersScheduling> {
        self {
            MainActor.assumeIsolated {
                RecurringReminderScheduler(deps: ContainerRecurringReminderSchedulerDeps())
            }
        }
        .singleton
    }

    /// What a tapped reminder opens; registered here because it also reads drafts and transactions.
    var resolveRecurringReminderUseCase: Factory<any ResolveRecurringReminderUseCase> {
        self {
            MainActor.assumeIsolated { ResolveRecurringReminderUseCaseImpl(deps: ContainerResolveRecurringReminderDeps()) }
        }
    }
}
