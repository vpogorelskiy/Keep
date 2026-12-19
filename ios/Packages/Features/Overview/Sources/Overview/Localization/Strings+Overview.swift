import Foundation
import Assets

extension Strings {
    /// Localized strings for Overview feature.
    public enum Overview {
        public static let title = String(
            localized: "overview.title",
            defaultValue: "Overview",
            bundle: .module
        )

        public static let emptyTitle = String(
            localized: "overview.empty.title",
            defaultValue: "No Spending",
            bundle: .module
        )

        public static let emptyMessage = String(
            localized: "overview.empty.message",
            defaultValue: "No expenses in this period",
            bundle: .module
        )

        public static let formType = String(
            localized: "overview.form.type",
            defaultValue: "Show",
            bundle: .module
        )

        public static let typeExpense = String(
            localized: "overview.type.expense",
            defaultValue: "Expenses",
            bundle: .module
        )

        public static let typeIncome = String(
            localized: "overview.type.income",
            defaultValue: "Income",
            bundle: .module
        )

        public static let emptyIncomeTitle = String(
            localized: "overview.empty.income.title",
            defaultValue: "No Income",
            bundle: .module
        )

        public static let emptyIncomeMessage = String(
            localized: "overview.empty.income.message",
            defaultValue: "No income in this period",
            bundle: .module
        )

        public static let periodPrevious = String(
            localized: "overview.period.previous",
            defaultValue: "Previous period",
            bundle: .module
        )

        public static let periodNext = String(
            localized: "overview.period.next",
            defaultValue: "Next period",
            bundle: .module
        )

        public static let donutTotal = String(
            localized: "overview.donut.total",
            defaultValue: "Total",
            bundle: .module
        )

        public static let byCategory = String(
            localized: "overview.byCategory",
            defaultValue: "By category",
            bundle: .module
        )

        public static let other = String(
            localized: "overview.other",
            defaultValue: "Other",
            bundle: .module
        )

        /// "5 categories", with plural forms per language.
        public static func categoryCount(_ count: Int) -> String {
            let format = NSLocalizedString(
                "overview.categoryCount",
                bundle: .module,
                value: "%lld categories",
                comment: "By category header trailing text"
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static let trends = String(
            localized: "overview.trends",
            defaultValue: "Trends",
            bundle: .module
        )

        /// "vs September", "vs 2025".
        public static func trendsComparison(_ previousPeriod: String) -> String {
            let format = String(
                localized: "overview.trends.comparison",
                defaultValue: "vs %@",
                bundle: .module
            )
            return String(format: format, previousPeriod)
        }

        public static let trendIncome = String(
            localized: "overview.trend.income",
            defaultValue: "Income",
            bundle: .module
        )

        public static let trendExpense = String(
            localized: "overview.trend.expense",
            defaultValue: "Expense",
            bundle: .module
        )

        public static let trendCashFlow = String(
            localized: "overview.trend.cashFlow",
            defaultValue: "Cash flow",
            bundle: .module
        )

        public static let trendBalance = String(
            localized: "overview.trend.balance",
            defaultValue: "Balance",
            bundle: .module
        )

        public static let showLineChart = String(
            localized: "overview.chartMode.showLine",
            defaultValue: "Show line chart",
            bundle: .module
        )

        public static let showDonutChart = String(
            localized: "overview.chartMode.showDonut",
            defaultValue: "Show donut chart",
            bundle: .module
        )

        public static let noSubcategory = String(
            localized: "overview.noSubcategory",
            defaultValue: "No subcategory",
            bundle: .module
        )

        /// "Food · No subcategory": the list of a parent category's own transactions.
        public static func noSubcategoryTitle(_ parentName: String) -> String {
            let format = String(
                localized: "overview.noSubcategory.title",
                defaultValue: "%@ · No subcategory",
                bundle: .module
            )
            return String(format: format, parentName)
        }

        public static let showAllTransactions = String(
            localized: "overview.showAllTransactions",
            defaultValue: "Show all transactions",
            bundle: .module
        )

        public static let lineChartAccessibilityLabel = String(
            localized: "overview.lineChart.accessibilityLabel",
            defaultValue: "Trends chart",
            bundle: .module
        )

        /// "$420.00, 38%": a donut slice's amount and its share of the period total, for VoiceOver.
        public static func sliceAccessibilityValue(amount: String, percent: String) -> String {
            let format = String(
                localized: "overview.slice.accessibilityValue",
                defaultValue: "%1$@, %2$@",
                bundle: .module
            )
            return String(format: format, amount, percent)
        }

        /// "Income: +$850.00", one item of the line chart's VoiceOver value.
        public static func trendAccessibilityValue(title: String, amount: String) -> String {
            let format = String(
                localized: "overview.trend.accessibilityValue",
                defaultValue: "%1$@: %2$@",
                bundle: .module
            )
            return String(format: format, title, amount)
        }
    }
}
