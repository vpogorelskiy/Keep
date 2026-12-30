import CoreDomain
import CoreUI

/// Sent by Settings › Manage › Recurring; the router pushes New or Edit Recurring.
public enum RecurringRulesActions: ViewAction {
    /// `+`, after the free rule limit check passed (or a purchase).
    case addRule
    case editRule(id: String)

    public var id: String {
        switch self {
        case .addRule:
            "recurringRules.add"
        case .editRule(let id):
            "recurringRules.edit.\(id)"
        }
    }
}

/// Sent by New / Edit Recurring; the router pushes the picker and reports the choice through
/// `RecurringRuleFormContext`.
public enum RecurringRuleFormActions: ViewAction {
    case selectAccount
    case selectCategory(categoryType: CategoryType)

    public var id: String {
        switch self {
        case .selectAccount:
            "recurringRuleForm.selectAccount"
        case .selectCategory(let categoryType):
            "recurringRuleForm.selectCategory.\(categoryType.rawValue)"
        }
    }
}
