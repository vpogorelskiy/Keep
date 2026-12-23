import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CombineCompat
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
    var recurringReminders: any RecurringRemindersScheduling { Container.shared.recurringReminderScheduler() }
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
    var relevantStoreChangesPublisher: AnyPublisher<Void, Never> {
        let hydration = Container.shared.localStoreHydrationService()
        // TODO(KEEP-134): pass the stream once the occurrences service reads it with `for await`.
        return AnyPublisher.following { hydration.storeChanges() }
            .filter { $0.touches([.recurringRule, .transaction]) }
            .map { _ in () }
            .eraseToAnyPublisher()
    }
    var willEnterForegroundPublisher: AnyPublisher<Void, Never> { AppLifecycleNotifications().willEnterForeground }
    var notificationCenter: NotificationCenter { .default }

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
    var occurrencesRunCompletedPublisher: AnyPublisher<Void, Never> {
        Container.shared.recurringOccurrencesService().runCompletedPublisher
            .map { _ in () }
            .eraseToAnyPublisher()
    }
    var willEnterForegroundPublisher: AnyPublisher<Void, Never> { AppLifecycleNotifications().willEnterForeground }
    var significantTimeChangePublisher: AnyPublisher<Void, Never> { AppLifecycleNotifications().significantTimeChange }
    var notificationCenter: NotificationCenter { .default }

    func isTransactionDeleted(id: String) async throws -> Bool {
        try await Container.shared.syncableStorage().isDeleted(collection: .transaction, id: id)
    }

    func categories() async throws -> [SpendingCategory] {
        try await Container.shared.categoryRepository().getCategories()
    }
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
    /// Its `runCompletedPublisher` is the hook for rescheduling reminders.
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
}
