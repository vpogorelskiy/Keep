import Assets
import CoreDomain
import CoreUI
import FactoryKit
import Observation
import RecurringApi
import SwiftUI

/// Resolves `RecurringRuleDestination` (New / Edit Recurring) inside the Settings sheet. The
/// form's account and category pickers push onto the same stack (`recurringRuleFormRouter`), and
/// adding an account from the picker pushes the account form (`accountsRouter`, at the form's site so
/// it doesn't stand between other Settings screens and their handlers).
struct RecurringRulesRouterModifier: ViewModifier {
    // MARK: - Constructors

    init(path: Binding<NavigationPath>) {
        _path = path
    }

    // MARK: - Public Methods

    func body(content: Content) -> some View {
        content
            .navigationDestination(for: RecurringRuleDestination.self) { destination in
                RecurringRuleFormHost(ruleId: destination.ruleId, path: $path)
            }
    }

    // MARK: - Private Variables

    @Binding private var path: NavigationPath
}

/// Routes New / Edit Recurring's pickers: `RecurringRuleFormActions` push the shared account and
/// category pickers, whose choice goes back through the form's `RecurringRuleFormContext`.
struct RecurringRuleFormRouterModifier: ViewModifier {
    // MARK: - Constructors

    init(
        path: Binding<NavigationPath>,
        context: RecurringRuleFormContext
    ) {
        _path = path
        self.context = context
    }

    // MARK: - Public Methods

    func body(content: Content) -> some View {
        content
            .actionHandler { action in
                guard let formAction = action as? RecurringRuleFormActions else { return }
                path.append(formAction)
            }
            .navigationDestination(for: RecurringRuleFormActions.self) { action in
                switch action {
                case .selectAccount:
                    pickerScreens.selectAccountScreen(title: Strings.Common.account) { id in
                        context.setAccount(accountId: id)
                    }
                case .selectCategory(let categoryType):
                    pickerScreens.categorySelectionScreen(
                        title: Strings.Common.category,
                        filteredBy: categoryType,
                        shortcutType: categoryType
                    ) { id in
                        context.setCategory(categoryId: id)
                        path.removeLastIfPresent()
                    }
                }
            }
    }

    // MARK: - Private Variables

    @Binding private var path: NavigationPath
    private let context: RecurringRuleFormContext

    private var pickerScreens: FormPickerScreens { FormPickerScreens(path: $path) }
}

// MARK: - RecurringRuleFormHost

/// Keeps the factory-built form (view and view model) for as long as it is pushed.
///
/// The destination closure runs again whenever Settings redraws, and a new view model would lose the input
/// and stop receiving the pickers' choices.
private struct RecurringRuleFormHost: View {
    // MARK: - Constructors

    init(
        ruleId: String?,
        path: Binding<NavigationPath>
    ) {
        _holder = State(wrappedValue: RecurringRuleFormHolder(ruleId: ruleId))
        _path = path
    }

    // MARK: - UI Structure

    var body: some View {
        holder.result.view
            .recurringRuleFormRouter(path: $path, context: holder.result.context)
            .accountsRouter(path: $path)
    }

    // MARK: - Private Variables

    @State private var holder: RecurringRuleFormHolder
    @Binding private var path: NavigationPath
}

/// The form built once per push, when it is first shown.
///
/// The host makes a holder on every `init` and `State` keeps the first, so the holder's `init` doesn't
/// call the factory.
@MainActor
@Observable
final class RecurringRuleFormHolder {
    // MARK: - Public Variables

    var result: RecurringRuleFormViewResult {
        if let built {
            return built
        }
        let result = factory.buildRecurringRuleFormView(ruleId: ruleId)
        built = result
        return result
    }

    // MARK: - Constructors

    init(
        ruleId: String?,
        factory: RecurringViewsFactory = Container.shared.appUIDeps().recurringViewsFactory
    ) {
        self.ruleId = ruleId
        self.factory = factory
    }

    // MARK: - Private Variables

    @ObservationIgnored private var built: RecurringRuleFormViewResult?
    private let ruleId: String?
    private let factory: RecurringViewsFactory
}

extension View {
    func recurringRulesRouter(path: Binding<NavigationPath>) -> some View {
        modifier(RecurringRulesRouterModifier(path: path))
    }

    func recurringRuleFormRouter(
        path: Binding<NavigationPath>,
        context: RecurringRuleFormContext
    ) -> some View {
        modifier(RecurringRuleFormRouterModifier(path: path, context: context))
    }
}
