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
import ReminderAlarms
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

    /// Due-day reminders; started from `AndroidLaunchTasks.run()`.
    var recurringReminderScheduler: Factory<any RecurringRemindersScheduling> {
        self {
            MainActor.assumeIsolated { RecurringReminderScheduler(deps: AndroidRecurringReminderSchedulerDeps()) }
        }
        .singleton
    }

    var resolveRecurringReminderUseCase: Factory<any ResolveRecurringReminderUseCase> {
        self {
            MainActor.assumeIsolated { ResolveRecurringReminderUseCaseImpl(deps: AndroidResolveRecurringReminderDeps()) }
        }
    }

    /// The pending reminders. An alarm also uses it in a process that runs nothing else, so it depends on no storage.
    var androidReminderCenter: Factory<AndroidReminderCenter> {
        self {
            MainActor.assumeIsolated {
                AndroidReminderCenter(
                    service: self.androidReminderService(),
                    fileURL: URL.applicationSupportDirectory.appendingPathComponent("pending-reminders.json")
                )
            }
        }
        .singleton
    }

    var androidReminderService: Factory<AndroidReminderService> {
        self { MainActor.assumeIsolated { AndroidReminderService() } }.singleton
    }

    var reminderTapRouter: Factory<ReminderTapRouter> {
        self { MainActor.assumeIsolated { ReminderTapRouter() } }.singleton
    }
}

// MARK: - Deps

private struct AndroidRecurringViewsFactoryDeps: RecurringViewsFactoryImplDeps {
    var recurringReminders: (any RecurringRemindersScheduling)? { Container.shared.recurringReminderScheduler() }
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

@MainActor
private struct AndroidRecurringReminderSchedulerDeps: RecurringReminderSchedulerDeps {
    var recurringRuleRepository: RecurringRuleRepository { Container.shared.recurringRuleRepository() }
    var recurringReminderRepository: RecurringReminderRepository { Container.shared.recurringReminderRepository() }
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var reminderNotificationCenter: RecurringReminderNotificationCentering { Container.shared.androidReminderCenter() }
    var notificationAuthorization: any NotificationAuthorizing {
        AndroidNotificationAuthorization(service: Container.shared.androidReminderService())
    }
    var clock: RecurringClock { SystemRecurringClock() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var notificationCenter: NotificationCenter { .default }

    func occurrencesRunCompletions() -> AsyncStream<RecurringOccurrencesReport> {
        Container.shared.recurringOccurrencesService().runCompletions()
    }
    func willEnterForeground() -> AsyncStream<Void> { AndroidLaunchTasks.shared.resumptions() }
    func significantTimeChanges() -> AsyncStream<Void> { KeepReminders.shared.clockChanges.events() }

    func isTransactionDeleted(id: String) async throws -> Bool {
        try await Container.shared.syncableStorage().isDeleted(collection: .transaction, id: id)
    }

    func categories() async throws -> [SpendingCategory] {
        try await Container.shared.categoryRepository().getCategories()
    }
}

@MainActor
private struct AndroidResolveRecurringReminderDeps: ResolveRecurringReminderUseCaseImplDeps {
    var recurringOccurrences: any RecurringOccurrencesRunning { Container.shared.recurringOccurrencesService() }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { Container.shared.getRecurringRulesUseCase() }
    var getDraftsUseCase: GetDraftsUseCase { Container.shared.getDraftsUseCase() }
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var documentAvailability: DocumentAvailability { Container.shared.cloudSharingStorage().documentAvailability }
}
