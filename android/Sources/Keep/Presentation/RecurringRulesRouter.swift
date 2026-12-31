import Assets
import CoreUI
import FactoryKit
import Observation
import RecurringApi
import SwiftUI

extension View {
    /// Resolves New and Edit Recurring pushed on `path` by the rules list.
    func recurringRulesRouter(path: Binding<NavigationPath>) -> some View {
        navigationDestination(for: RecurringRuleDestination.self) { destination in
            RecurringRuleFormHost(ruleId: destination.ruleId, path: path)
        }
    }
}

/// New or Edit Recurring.
struct RecurringRuleDestination: Hashable {
    /// The rule to edit; `nil` for a new one.
    let ruleId: String?
}

/// The recurring rules; their forms are pushed on `path`.
struct RecurringRulesListScreen: View {
    // MARK: - Public Variables

    @Binding var path: NavigationPath

    // MARK: - UI Structure

    var body: some View {
        Container.shared.recurringViewsFactory().buildRecurringRulesView()
            .actionHandler { action in
                switch action as? RecurringRulesActions {
                case .addRule:
                    path.append(RecurringRuleDestination(ruleId: nil))
                case .editRule(let id):
                    path.append(RecurringRuleDestination(ruleId: id))
                case nil:
                    break
                }
            }
    }
}

/// Keeps the form the factory built for as long as it is pushed, and routes its pickers.
struct RecurringRuleFormHost: View {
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
            .actionHandler { action in
                guard let action = action as? RecurringRuleFormActions else { return }
                path.append(action)
            }
            .navigationDestination(for: RecurringRuleFormActions.self) { action in
                switch action {
                case .selectAccount:
                    AccountPickerScreen(title: Strings.Common.account, path: $path) { id in
                        holder.result.context.setAccount(accountId: id)
                        path.removeLastIfPresent()
                    }
                    .toolbarBackground(AppColors.Background.grouped, for: .navigationBar)
                    .toolbarBackground(.visible, for: .navigationBar)
                case .selectCategory(let categoryType):
                    CategoryPickerScreen(type: categoryType) { id in
                        holder.result.context.setCategory(categoryId: id)
                        path.removeLastIfPresent()
                    }
                }
            }
    }

    // MARK: - Private Variables

    @State private var holder: RecurringRuleFormHolder
    @Binding private var path: NavigationPath
}

/// The form built once per push, when it is first shown.
///
/// The host makes a holder on every `init` and `State` keeps the first, so the holder's `init` doesn't call the factory.
@MainActor
@Observable
final class RecurringRuleFormHolder {
    // MARK: - Public Variables

    var result: RecurringRuleFormViewResult {
        if let built {
            return built
        }
        let result = Container.shared.recurringViewsFactory().buildRecurringRuleFormView(ruleId: ruleId)
        built = result
        return result
    }

    // MARK: - Constructors

    init(ruleId: String?) {
        self.ruleId = ruleId
    }

    // MARK: - Private Variables

    @ObservationIgnored private var built: RecurringRuleFormViewResult?
    private let ruleId: String?
}
