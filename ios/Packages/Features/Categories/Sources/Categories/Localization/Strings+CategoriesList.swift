import Assets
import Foundation

/// Strings of the Calm Native Categories screens (B09): list, deletion sheet, Add/Edit form and the
/// parent picker. Count strings use plural variations in `Localizable.xcstrings`.
public extension Strings.Categories {
    // MARK: - List

    static let search = String(
        localized: "categories.list.search",
        defaultValue: "Search",
        bundle: .module
    )

    static let reorder = String(
        localized: "categories.list.reorder",
        defaultValue: "Reorder",
        bundle: .module
    )

    static let collapsed = String(
        localized: "categories.list.collapsed",
        defaultValue: "Collapsed",
        bundle: .module
    )

    static let expanded = String(
        localized: "categories.list.expanded",
        defaultValue: "Expanded",
        bundle: .module
    )

    static let noSearchResults = String(
        localized: "categories.list.noSearchResults",
        defaultValue: "No categories found",
        bundle: .module
    )

    static let undo = String(
        localized: "categories.list.undo",
        defaultValue: "Undo",
        bundle: .module
    )

    static func subcategoryCount(_ count: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "categories.list.subcategoryCount", defaultValue: "%lld subcategories", bundle: .module),
            count
        )
    }

    static func deleted(_ name: String) -> String {
        String.localizedStringWithFormat(
            String(localized: "categories.list.deleted", defaultValue: "“%@” deleted", bundle: .module),
            name
        )
    }

    // MARK: - Deletion sheet

    static let moveTransactions = String(
        localized: "categories.list.moveTransactions",
        defaultValue: "Move transactions to",
        bundle: .module
    )

    static let leaveUncategorized = String(
        localized: "categories.list.leaveUncategorized",
        defaultValue: "Leave uncategorized",
        bundle: .module
    )

    static let chooseCategory = String(
        localized: "categories.list.chooseCategory",
        defaultValue: "Choose Category",
        bundle: .module
    )

    static let deleteCategory = String(
        localized: "categories.list.deleteCategory",
        defaultValue: "Delete Category",
        bundle: .module
    )

    static func deleteQuestion(_ name: String) -> String {
        String.localizedStringWithFormat(
            String(localized: "categories.delete.question", defaultValue: "Delete “%@”?", bundle: .module),
            name
        )
    }

    /// For a category with subcategories: what goes with it and how many transactions use them.
    static func deletionSummary(subcategories: Int, transactions: Int) -> String {
        String.localizedStringWithFormat(
            String(
                localized: "categories.delete.summary_with_subcategories",
                defaultValue: "Its %1$lld subcategories will be deleted too.\n%2$lld transactions use these categories.",
                bundle: .module
            ),
            subcategories,
            transactions
        )
    }

    /// For a category without subcategories.
    static func deletionTransactions(_ count: Int) -> String {
        String.localizedStringWithFormat(
            String(
                localized: "categories.delete.transactions",
                defaultValue: "%lld transactions use this category.",
                bundle: .module
            ),
            count
        )
    }

    static let deleteErrorGeneric = String(
        localized: "categories.delete.error.generic",
        defaultValue: "Couldn’t delete the category. Please try again.",
        bundle: .module
    )

    static let deleteErrorLoad = String(
        localized: "categories.delete.error.load",
        defaultValue: "Couldn’t load this category. Please try again.",
        bundle: .module
    )

    static let deleteErrorUndo = String(
        localized: "categories.delete.error.undo",
        defaultValue: "Couldn’t undo the deletion.",
        bundle: .module
    )

    static let deleteErrorMissing = String(
        localized: "categories.delete.error.missing",
        defaultValue: "This category no longer exists.",
        bundle: .module
    )

    static let deleteErrorInvalidDestination = String(
        localized: "categories.delete.error.invalid_destination",
        defaultValue: "Choose another category for the transactions.",
        bundle: .module
    )

    static let deleteErrorBusy = String(
        localized: "categories.delete.error.busy",
        defaultValue: "Another change is still being saved. Try again in a moment.",
        bundle: .module
    )

    static let deleteErrorRecovery = String(
        localized: "categories.delete.error.recovery",
        defaultValue: "Couldn’t finish deleting. Some categories or transactions may not have been restored.",
        bundle: .module
    )

    static let deleteErrorTransactionsChanged = String(
        localized: "categories.delete.error.transactions_changed",
        defaultValue: "Some transactions changed while deleting. Nothing was deleted. Please try again.",
        bundle: .module
    )

    // MARK: - Add / Edit form

    static let formTypeImmutable = String(
        localized: "categories.form.type_immutable",
        defaultValue: "A category’s type can’t be changed.",
        bundle: .module
    )

    static let formParentLabel = String(
        localized: "categories.form.parent_label",
        defaultValue: "Parent category",
        bundle: .module
    )

    static let formParentHint = String(
        localized: "categories.form.parent_hint",
        defaultValue: "Leave empty to make it a top-level category.",
        bundle: .module
    )

    static let formNone = String(
        localized: "categories.form.none",
        defaultValue: "None",
        bundle: .module
    )

    static let formClear = String(
        localized: "categories.form.clear",
        defaultValue: "Clear",
        bundle: .module
    )

    static let formIconEdit = String(
        localized: "categories.form.icon_edit",
        defaultValue: "Change icon",
        bundle: .module
    )

    // MARK: - Parent picker

    static let formParentPickerHint = String(
        localized: "categories.form.parent_picker_hint",
        defaultValue: "Make it a top-level category.",
        bundle: .module
    )

    static let parentExpenseHeader = String(
        localized: "categories.parent.expense_header",
        defaultValue: "Expense categories",
        bundle: .module
    )

    static let parentIncomeHeader = String(
        localized: "categories.parent.income_header",
        defaultValue: "Income categories",
        bundle: .module
    )
}
