import Assets
import Foundation

extension Strings {
    /// Localized strings for Categories feature.
    public enum Categories {
        // Screen titles
        public static let title = String(
            localized: "categories.title",
            defaultValue: "Categories",
            bundle: .module
        )

        // Empty state
        public static let emptyTitle = String(
            localized: "categories.empty.title",
            defaultValue: "No Categories",
            bundle: .module
        )

        public static let emptyMessage = String(
            localized: "categories.empty.message",
            defaultValue: "You haven't created any categories yet.\nTap the + button to add your first category.",
            bundle: .module
        )

        // Form fields
        public static let formName = String(
            localized: "categories.form.name",
            defaultValue: "Category Name",
            bundle: .module
        )

        public static let formParentCategory = String(
            localized: "categories.form.parent_category",
            defaultValue: "Parent Category",
            bundle: .module
        )

        public static let formNoParent = String(
            localized: "categories.form.no_parent",
            defaultValue: "None (Top Level)",
            bundle: .module
        )

        public static let formIsSubcategory = String(
            localized: "categories.form.is_subcategory",
            defaultValue: "Create as Subcategory",
            bundle: .module
        )

        // Loading
        public static let loading = String(
            localized: "categories.loading",
            defaultValue: "Loading categories...",
            bundle: .module
        )

        // Actions
        public static let tryAgain = String(
            localized: "categories.try_again",
            defaultValue: "Try Again",
            bundle: .module
        )

        // Labels
        public static let formType = String(
            localized: "categories.form.type",
            defaultValue: "Type",
            bundle: .module
        )

        public static let typeIncome = String(
            localized: "categories.type.income",
            defaultValue: "Income",
            bundle: .module
        )

        public static let typeExpense = String(
            localized: "categories.type.expense",
            defaultValue: "Expense",
            bundle: .module
        )

        public static let errorEmptyName = String(
            localized: "categories.error.empty_name",
            defaultValue: "Category name cannot be empty",
            bundle: .module
        )
    }
}
