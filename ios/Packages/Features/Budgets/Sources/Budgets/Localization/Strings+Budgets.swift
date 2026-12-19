import Assets
import Foundation

public extension Strings {
    enum Budgets {
        // MARK: - Budget tab

        public static let title = String(
            localized: "budgets.title",
            defaultValue: "Budget",
            bundle: .module
        )

        public static let editPlan = String(
            localized: "budgets.edit_plan",
            defaultValue: "Edit Plan",
            bundle: .module
        )

        public static let periodPrevious = String(
            localized: "budgets.period_previous",
            defaultValue: "Previous month",
            bundle: .module
        )

        public static let periodNext = String(
            localized: "budgets.period_next",
            defaultValue: "Next month",
            bundle: .module
        )

        public static let sectionSpending = String(
            localized: "budgets.section_spending",
            defaultValue: "Spending",
            bundle: .module
        )

        public static let sectionIncome = String(
            localized: "budgets.section_income",
            defaultValue: "Income",
            bundle: .module
        )

        public static let sectionSavings = String(
            localized: "budgets.section_savings",
            defaultValue: "Savings",
            bundle: .module
        )

        public static let sectionByCategory = String(
            localized: "budgets.section_by_category",
            defaultValue: "By Category",
            bundle: .module
        )

        public static let spent = String(
            localized: "budgets.spent",
            defaultValue: "spent",
            bundle: .module
        )

        public static let spentSoFar = String(
            localized: "budgets.spent_so_far",
            defaultValue: "spent so far",
            bundle: .module
        )

        public static func daysLeft(_ count: Int) -> String {
            String(
                localized: "budgets.days_left",
                defaultValue: "\(count) days left",
                bundle: .module
            )
        }

        public static func perDay(_ amount: String) -> String {
            String(
                localized: "budgets.per_day",
                defaultValue: "\(amount) a day",
                bundle: .module
            )
        }

        /// VoiceOver: a card's figure with its caption, e.g. "$2,340 spent".
        public static func spokenFigure(
            _ value: String,
            _ caption: String
        ) -> String {
            String(
                localized: "budgets.spoken_figure",
                defaultValue: "\(value) \(caption)",
                bundle: .module
            )
        }

        public static func amountOfAmount(
            _ part: String,
            _ whole: String
        ) -> String {
            String(
                localized: "budgets.amount_of_amount",
                defaultValue: "\(part) of \(whole)",
                bundle: .module
            )
        }

        public static func overPlan(_ amount: String) -> String {
            String(
                localized: "budgets.over_plan",
                defaultValue: "\(amount) over plan",
                bundle: .module
            )
        }

        /// Under the plan figure on the Spending and Savings cards.
        public static let planCaption = String(
            localized: "budgets.plan_caption",
            defaultValue: "plan",
            bundle: .module
        )

        /// Under the expected income on the Income card.
        public static let expectedCaption = String(
            localized: "budgets.expected_caption",
            defaultValue: "expected",
            bundle: .module
        )

        /// Under the received income of a past month.
        public static let receivedCaption = String(
            localized: "budgets.received_caption",
            defaultValue: "received",
            bundle: .module
        )

        /// Under the received income of the current month.
        public static let receivedSoFarCaption = String(
            localized: "budgets.received_so_far_caption",
            defaultValue: "received so far",
            bundle: .module
        )

        /// Under a category line's remaining amount.
        public static let leftWord = String(
            localized: "budgets.left_word",
            defaultValue: "left",
            bundle: .module
        )

        /// Under a category line's overspent amount.
        public static let overWord = String(
            localized: "budgets.over_word",
            defaultValue: "over",
            bundle: .module
        )

        public static let saved = String(
            localized: "budgets.saved",
            defaultValue: "saved",
            bundle: .module
        )

        public static let savedSoFar = String(
            localized: "budgets.saved_so_far",
            defaultValue: "saved so far",
            bundle: .module
        )

        public static let overspentSavings = String(
            localized: "budgets.overspent_savings",
            defaultValue: "spent more than received",
            bundle: .module
        )

        public static func belowPlan(_ amount: String) -> String {
            String(
                localized: "budgets.below_plan",
                defaultValue: "\(amount) below plan",
                bundle: .module
            )
        }

        public static func abovePlan(_ amount: String) -> String {
            String(
                localized: "budgets.above_plan",
                defaultValue: "\(amount) above plan",
                bundle: .module
            )
        }

        public static func lineLeft(_ amount: String) -> String {
            String(
                localized: "budgets.line_left",
                defaultValue: "\(amount) left",
                bundle: .module
            )
        }

        public static func lineOver(_ amount: String) -> String {
            String(
                localized: "budgets.line_over",
                defaultValue: "\(amount) over",
                bundle: .module
            )
        }

        public static func overCount(_ count: Int) -> String {
            String(
                localized: "budgets.over_count",
                defaultValue: "\(count) over",
                bundle: .module
            )
        }

        public static func closeCount(_ count: Int) -> String {
            String(
                localized: "budgets.close_count",
                defaultValue: "\(count) close",
                bundle: .module
            )
        }

        public static let aheadOfPace = String(
            localized: "budgets.ahead_of_pace",
            defaultValue: "ahead of pace",
            bundle: .module
        )

        public static let everythingElse = String(
            localized: "budgets.everything_else",
            defaultValue: "Everything else",
            bundle: .module
        )

        public static let everythingElseSubtitle = String(
            localized: "budgets.everything_else_subtitle",
            defaultValue: "All other expense categories",
            bundle: .module
        )

        public static let planYourMonth = String(
            localized: "budgets.plan_your_month",
            defaultValue: "Plan your month",
            bundle: .module
        )

        public static let planYourMonthMessage = String(
            localized: "budgets.plan_your_month_message",
            defaultValue: "Split your expected income across main categories and see what’s left to save.",
            bundle: .module
        )

        public static let createPlan = String(
            localized: "budgets.create_plan",
            defaultValue: "Create Plan",
            bundle: .module
        )

        // MARK: - Home tab: This month

        /// Header of the This month section on Home.
        public static let thisMonth = String(
            localized: "budgets.home_this_month",
            defaultValue: "This month",
            bundle: .module
        )

        /// Under what's left to spend: "left of $3,100" (the planned spending).
        public static func leftOf(_ planned: String) -> String {
            String(
                localized: "budgets.home_left_of",
                defaultValue: "left of \(planned)",
                bundle: .module
            )
        }

        /// Under the amount over the plan: "over plan of $3,100" (the planned spending).
        public static func overPlanOf(_ planned: String) -> String {
            String(
                localized: "budgets.home_over_plan_of",
                defaultValue: "over plan of \(planned)",
                bundle: .module
            )
        }

        /// Under the daily amount still left to spend ("$63" / "a day").
        public static let aDay = String(
            localized: "budgets.home_a_day",
            defaultValue: "a day",
            bundle: .module
        )
    }

    /// The plan editor and its category picker.
    enum BudgetEditor {
        // MARK: - Editor

        public static let editorTitle = String(
            localized: "budgets.editor_title",
            defaultValue: "Monthly Budget",
            bundle: .module
        )

        public static let expectedIncome = String(
            localized: "budgets.expected_income",
            defaultValue: "Expected monthly income",
            bundle: .module
        )

        public static let savings = String(
            localized: "budgets.savings",
            defaultValue: "Savings",
            bundle: .module
        )

        public static let overPlanned = String(
            localized: "budgets.over_planned",
            defaultValue: "Over-planned",
            bundle: .module
        )

        public static let legendCategories = String(
            localized: "budgets.legend_categories",
            defaultValue: "Categories",
            bundle: .module
        )

        public static let legendOverIncome = String(
            localized: "budgets.legend_over_income",
            defaultValue: "Over income",
            bundle: .module
        )

        public static let sectionPlannedSpending = String(
            localized: "budgets.section_planned_spending",
            defaultValue: "Planned Spending",
            bundle: .module
        )

        public static let addCategory = String(
            localized: "budgets.add_category",
            defaultValue: "Add category",
            bundle: .module
        )

        public static let editorFooter = String(
            localized: "budgets.editor_footer",
            defaultValue: "Savings is your income minus the plan. The plan repeats every month.",
            bundle: .module
        )

        public static func editorFooterOver(_ amount: String) -> String {
            String(
                localized: "budgets.editor_footer_over",
                defaultValue: "The plan is \(amount) more than your income. You can still save it.",
                bundle: .module
            )
        }

        public static let editorIncomeRequired = String(
            localized: "budgets.editor_income_required",
            defaultValue: "Enter your expected monthly income to save the plan.",
            bundle: .module
        )

        public static let deletePlan = String(
            localized: "budgets.delete_plan",
            defaultValue: "Delete Plan",
            bundle: .module
        )

        public static let deletePlanTitle = String(
            localized: "budgets.delete_plan_title",
            defaultValue: "Delete the budget plan?",
            bundle: .module
        )

        public static let deletePlanMessage = String(
            localized: "budgets.delete_plan_message",
            defaultValue: "The plan is removed for everyone who shares this data. Your transactions stay.",
            bundle: .module
        )

        public static let removeLine = String(
            localized: "budgets.remove_line",
            defaultValue: "Remove",
            bundle: .module
        )

        public static func removeLineAccessibility(_ categoryName: String) -> String {
            String(
                localized: "budgets.remove_line_a11y",
                defaultValue: "Remove \(categoryName)",
                bundle: .module
            )
        }

        public static let saveFailed = String(
            localized: "budgets.save_failed",
            defaultValue: "The plan couldn’t be saved. Please try again.",
            bundle: .module
        )

        public static let deleteFailed = String(
            localized: "budgets.delete_failed",
            defaultValue: "The plan couldn’t be deleted. Please try again.",
            bundle: .module
        )

        // MARK: - Category picker

        public static let pickerTitle = String(
            localized: "budgets.picker_title",
            defaultValue: "Add Categories",
            bundle: .module
        )

        public static let pickerSection = String(
            localized: "budgets.picker_section",
            defaultValue: "Expense Categories",
            bundle: .module
        )

        public static func selectedCount(_ count: Int) -> String {
            String(
                localized: "budgets.selected_count",
                defaultValue: "\(count) selected",
                bundle: .module
            )
        }

        public static let pickerFooter = String(
            localized: "budgets.picker_footer",
            defaultValue: "Categories already in the plan aren’t listed. Subcategories count toward their parent’s amount.",
            bundle: .module
        )

        public static let pickerEmpty = String(
            localized: "budgets.picker_empty",
            defaultValue: "Every expense category is already in the plan.",
            bundle: .module
        )

        // MARK: - Accessibility

        public static func lineAccessibilityValue(
            _ spent: String,
            _ planned: String
        ) -> String {
            String(
                localized: "budgets.line_accessibility_value",
                defaultValue: "\(spent) of \(planned)",
                bundle: .module
            )
        }

        public static let paceMarker = String(
            localized: "budgets.pace_marker",
            defaultValue: "Today’s pace",
            bundle: .module
        )
    }
}
