import Analytics
import CoreDomain
import FactoryKit
import Foundation
import RecurringApi
import StorageApi

public extension Container {
    // MARK: - Use Cases

    var getRecurringRulesUseCase: Factory<GetRecurringRulesUseCase> {
        self { GetRecurringRulesUseCaseImpl(deps: RecurringRuleDeps()) }
            .shared
    }

    var observeRecurringRulesUseCase: Factory<ObserveRecurringRulesUseCase> {
        self { ObserveRecurringRulesUseCaseImpl(deps: RecurringRuleDeps()) }
            .shared
    }

    var saveRecurringRuleUseCase: Factory<SaveRecurringRuleUseCase> {
        self { SaveRecurringRuleUseCaseImpl(deps: RecurringRuleDeps()) }
            .shared
    }

    var deleteRecurringRuleUseCase: Factory<DeleteRecurringRuleUseCase> {
        self { DeleteRecurringRuleUseCaseImpl(deps: RecurringRuleDeps()) }
            .shared
    }

    var getRecurringReminderUseCase: Factory<GetRecurringReminderUseCase> {
        self { GetRecurringReminderUseCaseImpl(repository: self.recurringReminderRepository()) }
            .shared
    }

    var saveRecurringReminderUseCase: Factory<SaveRecurringReminderUseCase> {
        self { SaveRecurringReminderUseCaseImpl(repository: self.recurringReminderRepository()) }
            .shared
    }

    // MARK: - Presentation

    /// One channel from Edit Recurring to the Recurring list underneath it.
    var recurringRulesFeedback: Factory<RecurringRulesFeedback> {
        self { MainActor.assumeIsolated { RecurringRulesFeedback() } }
            .singleton
    }
}

/// The rule use cases read and write rules, drafts and reminder settings (Storage). The generator, the
/// reminder scheduler and Save with Repeat also need Transactions' use cases, so they are registered in
/// Integration's `Container+Recurring`.
private struct RecurringRuleDeps:
    GetRecurringRulesUseCaseImplDeps,
    SaveRecurringRuleUseCaseImplDeps,
    DeleteRecurringRuleUseCaseImplDeps {
    var recurringRuleRepository: RecurringRuleRepository { Container.shared.recurringRuleRepository() }
    var recurringReminderRepository: RecurringReminderRepository { Container.shared.recurringReminderRepository() }
    var draftRepository: DraftRepository { Container.shared.draftRepository() }
    var clock: RecurringClock { SystemRecurringClock() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var currentUserName: String? { Container.shared.userDefaultsStorage().sharingUserName }
}
