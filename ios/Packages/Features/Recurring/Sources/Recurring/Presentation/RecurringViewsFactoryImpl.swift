import AccountsApi
import Analytics
import CategoriesApi
import CoreDomain
import FactoryKit
import Foundation
import RecurringApi
import SwiftUI
import TagsApi

public protocol RecurringViewsFactoryImplDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var tagsViewsFactory: TagsViewsFactory { get }
    /// Runs the occurrence generator (built in Integration): a rule saved from the form generates its due
    /// days at once.
    var recurringOccurrences: any RecurringOccurrencesRunning { get }
    /// Recurring reminders (built in Integration): the notification permission behind Remind me.
    var recurringReminders: any RecurringRemindersScheduling { get }
}

public final class RecurringViewsFactoryImpl: RecurringViewsFactory {
    public typealias Deps = RecurringViewsFactoryImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    @MainActor
    public func buildRecurringRulesView() -> AnyView {
        let deps = RecurringRulesViewModelDepsImpl(
            observeAccountsUseCase: deps.observeAccountsUseCase,
            observeCategoriesUseCase: deps.observeCategoriesUseCase
        )
        // Built lazily by the screen (it owns the view model), not on every rebuild of Settings.
        return AnyView(RecurringRulesScreen(viewModel: RecurringRulesViewModel(deps: deps)))
    }

    @MainActor
    public func buildRecurringRuleFormView(ruleId: String?) -> RecurringRuleFormViewResult {
        let viewModel = RecurringRuleFormViewModel(
            deps: RecurringRuleFormViewModelDepsImpl(
                observeAccountsUseCase: deps.observeAccountsUseCase,
                observeCategoriesUseCase: deps.observeCategoriesUseCase,
                recurringOccurrences: deps.recurringOccurrences,
                recurringReminders: deps.recurringReminders
            ),
            ruleId: ruleId
        )
        return RecurringRuleFormViewResult(
            view: AnyView(
                RecurringRuleFormView(
                    viewModel: viewModel,
                    tagsViewsFactory: deps.tagsViewsFactory
                )
            ),
            context: viewModel
        )
    }

    @MainActor
    public func buildRepeatSheet(
        settings: RepeatSettings?,
        startDate: Date,
        onApply: @escaping (RepeatSettings?) -> Void
    ) -> AnyView {
        // Built when ↻ is tapped and kept by the transaction form while the sheet is open, so the
        // working copy survives the form's redraws.
        let viewModel = RepeatSettingsViewModel(
            reminders: deps.recurringReminders,
            settings: settings,
            startDate: startDate
        )
        return AnyView(RepeatSheet(viewModel: viewModel, onApply: onApply))
    }

    // MARK: - Private Variables

    private let deps: Deps
}

// MARK: - RecurringRulesViewModelDeps

private struct RecurringRulesViewModelDepsImpl: RecurringRulesViewModelDeps {
    let observeAccountsUseCase: ObserveAccountsUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase

    // Registered in this module.
    var observeRecurringRulesUseCase: ObserveRecurringRulesUseCase { Container.shared.observeRecurringRulesUseCase() }
    var deleteRecurringRuleUseCase: DeleteRecurringRuleUseCase { Container.shared.deleteRecurringRuleUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var feedback: RecurringRulesFeedback { Container.shared.recurringRulesFeedback() }
}

// MARK: - RecurringRuleFormViewModelDeps

private struct RecurringRuleFormViewModelDepsImpl: RecurringRuleFormViewModelDeps {
    let observeAccountsUseCase: ObserveAccountsUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase
    let recurringOccurrences: any RecurringOccurrencesRunning
    let recurringReminders: any RecurringRemindersScheduling

    // Registered in this module.
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { Container.shared.getRecurringRulesUseCase() }
    var saveRecurringRuleUseCase: SaveRecurringRuleUseCase { Container.shared.saveRecurringRuleUseCase() }
    var deleteRecurringRuleUseCase: DeleteRecurringRuleUseCase { Container.shared.deleteRecurringRuleUseCase() }
    var getRecurringReminderUseCase: GetRecurringReminderUseCase { Container.shared.getRecurringReminderUseCase() }
    var saveRecurringReminderUseCase: SaveRecurringReminderUseCase { Container.shared.saveRecurringReminderUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var feedback: RecurringRulesFeedback { Container.shared.recurringRulesFeedback() }

    var preferredAccountId: String? {
        let storage = Container.shared.userDefaultsStorage()
        return storage.defaultAccountId ?? storage.lastUsedAccountId
    }
}
