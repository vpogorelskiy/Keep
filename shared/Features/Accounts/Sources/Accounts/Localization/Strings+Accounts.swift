import Assets
import CoreDomain
import Foundation

extension Strings {
    /// Localized strings for Accounts feature.
    public enum Accounts {
        // Screen titles
        public static let title = String(
            localized: "accounts.title",
            defaultValue: "Accounts",
            bundle: .module
        )

        public static func deleteAccountAlertTitle(accountName: String) -> String {
            String(
                format: String(
                    localized: "accounts.delete.title",
                    defaultValue: "Delete account %@?",
                    bundle: .module
                ),
                locale: .current,
                accountName
            )
        }

        public static let deleteAccountAlertMessage = String(
            localized: "accounts.delete.message",
            defaultValue: "All transactions from this account will also be deleted",
            bundle: .module
        )

        // Empty state
        public static let emptyTitle = String(
            localized: "accounts.empty.title",
            defaultValue: "No Accounts",
            bundle: .module
        )

        public static let emptyMessage = String(
            localized: "accounts.empty.message",
            defaultValue: "You haven't created any accounts yet.\nTap the + button to add your first account.",
            bundle: .module
        )

        // Form fields
        public static let formName = String(
            localized: "accounts.form.name",
            defaultValue: "Account Name",
            bundle: .module
        )

        public static let formType = String(
            localized: "accounts.form.type",
            defaultValue: "Account Type",
            bundle: .module
        )

        public static let formCurrency = String(
            localized: "accounts.form.currency",
            defaultValue: "Currency",
            bundle: .module
        )

        public static let formStartingBalance = String(
            localized: "accounts.form.initial_balance",
            defaultValue: "Starting balance",
            bundle: .module
        )

        public static let formColor = String(
            localized: "accounts.form.color",
            defaultValue: "Color",
            bundle: .module
        )

        public static let formIcon = String(
            localized: "accounts.form.icon",
            defaultValue: "Icon",
            bundle: .module
        )

        // Account types
        public static func accountTypeName(_ type: AccountType) -> String {
            switch type {
            case .cash:
                return String(localized: "accounts.type.cash", defaultValue: "Cash", bundle: .module)
            case .bankAccount:
                return String(localized: "accounts.type.bank_account", defaultValue: "Bank account", bundle: .module)
            case .savings:
                return String(localized: "accounts.type.savings", defaultValue: "Savings", bundle: .module)
            case .eWallet:
                return String(localized: "accounts.type.e_wallet", defaultValue: "E-wallet", bundle: .module)
            case .creditCard:
                return String(localized: "accounts.type.credit_card", defaultValue: "Credit card", bundle: .module)
            case .loan:
                return String(localized: "accounts.type.loan", defaultValue: "Loan", bundle: .module)
            case .investment:
                return String(localized: "accounts.type.investment", defaultValue: "Investment", bundle: .module)
            case .other:
                return String(localized: "accounts.type.other", defaultValue: "Other", bundle: .module)
            }
        }

        /// What a type covers, under its name in the account type picker.
        public static func accountTypeDescription(_ type: AccountType) -> String {
            switch type {
            case .cash:
                return String(localized: "accounts.type.cash.description", defaultValue: "Notes and coins", bundle: .module)
            case .bankAccount:
                return String(localized: "accounts.type.bank_account.description", defaultValue: "Checking or current account", bundle: .module)
            case .savings:
                return String(localized: "accounts.type.savings.description", defaultValue: "Savings accounts and deposits", bundle: .module)
            case .eWallet:
                return String(localized: "accounts.type.e_wallet.description", defaultValue: "PayPal, prepaid and gift cards", bundle: .module)
            case .creditCard:
                return String(localized: "accounts.type.credit_card.description", defaultValue: "Including overdrafts and credit lines", bundle: .module)
            case .loan:
                return String(localized: "accounts.type.loan.description", defaultValue: "Mortgage, car or personal loan", bundle: .module)
            case .investment:
                return String(localized: "accounts.type.investment.description", defaultValue: "Brokerage, pension, crypto", bundle: .module)
            case .other:
                return String(localized: "accounts.type.other.description", defaultValue: "Property, vehicles, anything else", bundle: .module)
            }
        }

        // Account form
        public static let formTypeLabel = String(
            localized: "accounts.form.type_label",
            defaultValue: "Type",
            bundle: .module
        )

        public static let formTypeFootnote = String(
            localized: "accounts.form.type_footnote",
            defaultValue: "Sets the icon and the group in the Accounts list.",
            bundle: .module
        )

        public static let formIncludeInNetWorth = String(
            localized: "accounts.form.include_in_net_worth",
            defaultValue: "Include in net worth",
            bundle: .module
        )

        public static let formDefaultAccount = String(
            localized: "accounts.form.default_account",
            defaultValue: "Default account",
            bundle: .module
        )

        public static let formNetWorthFootnote = String(
            localized: "accounts.form.net_worth_footnote",
            defaultValue: "Accounts outside net worth still show in their group.",
            bundle: .module
        )

        public static let formChangeIcon = String(
            localized: "accounts.form.change_icon",
            defaultValue: "Change icon",
            bundle: .module
        )

        public static let formClearName = String(
            localized: "accounts.form.clear_name",
            defaultValue: "Clear name",
            bundle: .module
        )

        public static let deleteAccount = String(
            localized: "accounts.delete_account",
            defaultValue: "Delete Account",
            bundle: .module
        )

        // Net worth summary
        public static let netWorth = String(
            localized: "accounts.net_worth",
            defaultValue: "Net worth",
            bundle: .module
        )

        /// Header of the Balance section on Home.
        public static let homeBalance = String(
            localized: "accounts.home_balance",
            defaultValue: "Balance",
            bundle: .module
        )

        /// Under the net worth on Home's Balance card.
        public static let homeNetWorthCaption = String(
            localized: "accounts.home_net_worth_caption",
            defaultValue: "net worth",
            bundle: .module
        )

        /// VoiceOver on Home's Balance card: a figure after its name, e.g. "Assets $15,590.50".
        public static func spokenFigure(
            _ name: String,
            _ amount: String
        ) -> String {
            String(
                localized: "accounts.home_spoken_figure",
                defaultValue: "\(name) \(amount)",
                bundle: .module
            )
        }

        public static let assets = String(
            localized: "accounts.assets",
            defaultValue: "Assets",
            bundle: .module
        )

        public static let liabilities = String(
            localized: "accounts.liabilities",
            defaultValue: "Liabilities",
            bundle: .module
        )

        // Group headers
        public static let groupCashAndBank = String(
            localized: "accounts.group.cash_and_bank",
            defaultValue: "Cash & Bank",
            bundle: .module
        )

        public static let groupCredit = String(
            localized: "accounts.group.credit",
            defaultValue: "Credit",
            bundle: .module
        )

        public static let groupSavingsAndInvestments = String(
            localized: "accounts.group.savings_and_investments",
            defaultValue: "Savings & Investments",
            bundle: .module
        )

        public static let groupOther = String(
            localized: "accounts.group.other",
            defaultValue: "Other",
            bundle: .module
        )

        // Group-by menu
        /// The title of the Group-by section in the accounts list's "…" menu.
        public static let groupBy = String(
            localized: "accounts.group_by",
            defaultValue: "Group by:",
            bundle: .module
        )

        /// VoiceOver label for the "…" toolbar button that opens the Group-by menu.
        public static let groupingMenu = String(
            localized: "accounts.grouping_menu",
            defaultValue: "Group by",
            bundle: .module
        )

        /// Account row subtitle, "Type · Currency". The default account is marked by a star after its
        /// name instead (`AccountRow`).
        public static func rowSubtitle(
            typeName: String,
            currencyCode: String
        ) -> String {
            let format = String(
                localized: "accounts.row.subtitle",
                defaultValue: "%1$@ · %2$@",
                bundle: .module
            )
            return String(format: format, locale: .current, typeName, currencyCode)
        }

        // Loading
        public static let loading = String(
            localized: "accounts.loading",
            defaultValue: "Loading accounts...",
            bundle: .module
        )

        // Actions
        public static let setAsDefault = String(
            localized: "accounts.set_as_default",
            defaultValue: "Set as Default",
            bundle: .module
        )

        // Error messages
        public static let errorAccountNameCannotBeEmpty = String(
            localized: "accounts.error.account_name_cannot_be_empty",
            defaultValue: "Account name cannot be empty",
            bundle: .module
        )

        public static let errorInitialBalanceMustBePositive = String(
            localized: "accounts.error.initial_balance_must_be_positive",
            defaultValue: "Initial balance must be positive",
            bundle: .module
        )

        public static let errorInvalidBalanceAmount = String(
            localized: "accounts.error.invalid_balance_amount",
            defaultValue: "Invalid balance amount",
            bundle: .module
        )

        public static let errorAccountNotFound = String(
            localized: "accounts.error.account_not_found",
            defaultValue: "Account not found",
            bundle: .module
        )
    }
}
