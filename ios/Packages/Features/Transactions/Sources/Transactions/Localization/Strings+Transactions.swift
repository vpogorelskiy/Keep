import Foundation
import Assets

extension Strings {
    /// Localized strings of the Transactions feature.
    public enum Transactions {
        // Screen titles
        public static let edit = String(
            localized: "transactions.edit",
            defaultValue: "Edit Transaction",
            bundle: .module
        )

        // Empty state
        public static let emptyTitle = String(
            localized: "transactions.empty.title",
            defaultValue: "No Transactions",
            bundle: .module
        )

        public static let emptyMessage = String(
            localized: "transactions.empty.message",
            defaultValue: "Create your first transaction to start tracking your finances",
            bundle: .module
        )

        public static let drafts = String(
            localized: "transactions.drafts",
            defaultValue: "Drafts",
            bundle: .module
        )

        // Form fields
        public static let formNoAccount = String(
            localized: "transactions.form.noAccount",
            defaultValue: "No account",
            bundle: .module
        )

        public static let formNoCategory = String(
            localized: "transactions.form.noCategory",
            defaultValue: "No category",
            bundle: .module
        )

        public static let formFromTo = String(
            localized: "transactions.form.fromTo",
            defaultValue: "From / To",
            bundle: .module
        )

        public static let formDate = String(
            localized: "transactions.form.date",
            defaultValue: "Date",
            bundle: .module
        )

        public static let formDetails = String(
            localized: "transactions.form.details",
            defaultValue: "Details",
            bundle: .module
        )

        public static let formSave = String(
            localized: "transactions.form.save",
            defaultValue: "Save",
            bundle: .module
        )

        // MARK: - Split

        public static let splitTitle = String(
            localized: "transactions.split.title",
            defaultValue: "Split Transaction",
            bundle: .module
        )

        public static let splitButton = String(
            localized: "transactions.split.button",
            defaultValue: "Split across categories",
            bundle: .module
        )

        public static let splitAnnouncement = String(
            localized: "transactions.split.announcement",
            defaultValue: "Split transaction",
            bundle: .module
        )

        public static let splitHeader = String(
            localized: "transactions.split.header",
            defaultValue: "Split by category",
            bundle: .module
        )

        /// "$95.40 of $120.00".
        public static func splitProgress(assigned: String, total: String) -> String {
            let format = String(
                localized: "transactions.split.progress",
                defaultValue: "%1$@ of %2$@",
                bundle: .module
            )
            return String(format: format, assigned, total)
        }

        public static let splitAssignRemaining = String(
            localized: "transactions.split.assignRemaining",
            defaultValue: "Assign remaining",
            bundle: .module
        )

        public static let splitAssignRemainingSubtitle = String(
            localized: "transactions.split.assignRemainingSubtitle",
            defaultValue: "Choose a category",
            bundle: .module
        )

        public static func splitOverBy(_ amount: String) -> String {
            let format = String(
                localized: "transactions.split.overBy",
                defaultValue: "Over by %@",
                bundle: .module
            )
            return String(format: format, amount)
        }

        public static func splitNewTotal(_ amount: String) -> String {
            let format = String(
                localized: "transactions.split.newTotal",
                defaultValue: "New total: %@",
                bundle: .module
            )
            return String(format: format, amount)
        }

        public static let splitSetTotal = String(
            localized: "transactions.split.setTotal",
            defaultValue: "Set total",
            bundle: .module
        )

        public static let splitAddCategory = String(
            localized: "transactions.split.addCategory",
            defaultValue: "Add category",
            bundle: .module
        )

        public static let splitAddCategoryTitle = String(
            localized: "transactions.split.addCategoryTitle",
            defaultValue: "Add Category",
            bundle: .module
        )

        public static let splitEditCategoryTitle = String(
            localized: "transactions.split.editCategoryTitle",
            defaultValue: "Edit Category",
            bundle: .module
        )

        public static let splitReceiptTotal = String(
            localized: "transactions.split.receiptTotal",
            defaultValue: "Receipt Total",
            bundle: .module
        )

        public static func splitAssignedHint(_ amount: String) -> String {
            let format = String(
                localized: "transactions.split.assignedHint",
                defaultValue: "%@ assigned to categories",
                bundle: .module
            )
            return String(format: format, amount)
        }

        public static func splitLeftHint(_ amount: String) -> String {
            let format = String(
                localized: "transactions.split.leftHint",
                defaultValue: "%@ left to split",
                bundle: .module
            )
            return String(format: format, amount)
        }

        public static func splitOverHint(_ amount: String) -> String {
            let format = String(
                localized: "transactions.split.overHint",
                defaultValue: "%@ over the total",
                bundle: .module
            )
            return String(format: format, amount)
        }

        public static let formSaveExpense = String(
            localized: "transactions.form.saveExpense",
            defaultValue: "Save Expense",
            bundle: .module
        )

        public static let formSaveIncome = String(
            localized: "transactions.form.saveIncome",
            defaultValue: "Save Income",
            bundle: .module
        )

        public static let formSaveTransfer = String(
            localized: "transactions.form.saveTransfer",
            defaultValue: "Save Transfer",
            bundle: .module
        )

        public static let formEditAmountHint = String(
            localized: "transactions.form.editAmountHint",
            defaultValue: "Double-tap to edit amount",
            bundle: .module
        )

        /// "1 USD = 0.92 EUR".
        public static func formExchangeRate(from source: String, rate: String, to target: String) -> String {
            let format = String(
                localized: "transactions.form.exchangeRate",
                defaultValue: "1 %1$@ = %2$@ %3$@",
                bundle: .module
            )
            return String(format: format, source, rate, target)
        }

        public static let formNotesPlaceholder = String(
            localized: "transactions.form.notesPlaceholder",
            defaultValue: "Note",
            bundle: .module
        )

        public static let formAddNote = String(
            localized: "transactions.form.addNote",
            defaultValue: "Add note",
            bundle: .module
        )

        public static let formSelectFavorite = String(
            localized: "transactions.form.selectFavorite",
            defaultValue: "Select favorite",
            bundle: .module
        )

        /// Toast after a save whose transaction was saved but whose star-picked or named favorite wasn't.
        public static let formFavoriteSaveFailed = String(
            localized: "transactions.form.favoriteSaveFailed",
            defaultValue: "Couldn't save the favorite",
            bundle: .module
        )

        public static let formSearchFavorites = String(
            localized: "transactions.form.searchFavorites",
            defaultValue: "Search favorites",
            bundle: .module
        )

        public static let formSectionNew = String(
            localized: "transactions.form.section.new",
            defaultValue: "New",
            bundle: .module
        )

        public static let formSectionFavorites = String(
            localized: "transactions.form.section.favorites",
            defaultValue: "Favorites",
            bundle: .module
        )

        /// Favorite picker: recently used favorites.
        public static let favoritesRecent = String(
            localized: "transactions.favorites.recent",
            defaultValue: "Recent",
            bundle: .module
        )

        /// Favorite picker: every favorite, in the user's order (as on Home and the Favorites screen).
        public static let favoritesAll = String(
            localized: "transactions.favorites.all",
            defaultValue: "All favorites",
            bundle: .module
        )

        /// Favorite picker: uses the typed text as the transaction's name.
        public static func favoritesUseName(_ name: String) -> String {
            let format = String(
                localized: "transactions.favorites.use_name",
                defaultValue: "Use \u{201C}%@\u{201D}",
                bundle: .module
            )
            return String(format: format, name)
        }

        /// Favorite picker: note under the “Use …” row.
        public static let favoritesUseNameFootnote = String(
            localized: "transactions.favorites.use_name_footnote",
            defaultValue: "Saved as a favorite when you save the transaction.",
            bundle: .module
        )

        /// Favorite picker: no favorite matches the search.
        public static func favoritesNoMatches(_ query: String) -> String {
            let format = String(
                localized: "transactions.favorites.no_matches",
                defaultValue: "No favorites match \u{201C}%@\u{201D}",
                bundle: .module
            )
            return String(format: format, query)
        }

        /// Favorite picker: empty state title.
        public static let favoritesEmptyTitle = String(
            localized: "transactions.favorites.empty_title",
            defaultValue: "No favorites yet",
            bundle: .module
        )

        /// Favorite picker: empty state message.
        public static let favoritesEmptyMessage = String(
            localized: "transactions.favorites.empty_message",
            defaultValue: "Type a name above to use it for this transaction. Transactions you save with a name become favorites.",
            bundle: .module
        )

        /// Favorite picker: removes the transaction's name.
        public static let favoritesRemoveName = String(
            localized: "transactions.favorites.remove_name",
            defaultValue: "Remove name",
            bundle: .module
        )

        public static func formAddFavorite(_ name: String) -> String {
            let format = String(
                localized: "transactions.form.addFavorite",
                defaultValue: "Add \"%@\"",
                bundle: .module
            )
            return String(format: format, name)
        }

        public static let formCancel = String(
            localized: "transactions.form.cancel",
            defaultValue: "Cancel",
            bundle: .module
        )

        public static let formInvalidData = String(
            localized: "transactions.form.invalidData",
            defaultValue: "Please fill in all required fields correctly",
            bundle: .module
        )

        public static let selectAccount = String(
            localized: "transactions.select_account",
            defaultValue: "Select Account",
            bundle: .module
        )

        // Swipe actions
        public static let swipeFavorite = String(
            localized: "transactions.swipe.favorite",
            defaultValue: "Favorite",
            bundle: .module
        )

        public static let swipeCopy = String(
            localized: "transactions.swipe.copy",
            defaultValue: "Copy",
            bundle: .module
        )

        // Undo after a delete
        public static let deleted = String(
            localized: "transactions.deleted",
            defaultValue: "Transaction deleted",
            bundle: .module
        )

        public static let undo = String(
            localized: "transactions.deleted.undo",
            defaultValue: "Undo",
            bundle: .module
        )

        public static let undoError = String(
            localized: "transactions.deleted.undo.error",
            defaultValue: "Couldn’t undo the deletion.",
            bundle: .module
        )

        // Labels
        public static let accountName = String(
            localized: "transactions.account_name",
            defaultValue: "Account Name",
            bundle: .module
        )

        // Date labels
        public static let today = String(
            localized: "transactions.today",
            defaultValue: "Today",
            bundle: .module
        )

        public static let yesterday = String(
            localized: "transactions.yesterday",
            defaultValue: "Yesterday",
            bundle: .module
        )

        public static let tomorrow = String(
            localized: "transactions.tomorrow",
            defaultValue: "Tomorrow",
            bundle: .module
        )

        // Error messages
        public static let errorAmountMustBeGreaterThanZero = String(
            localized: "transactions.error.amount_must_be_greater_than_zero",
            defaultValue: "Amount must be greater than zero",
            bundle: .module
        )

        public static let errorAccountRequired = String(
            localized: "transactions.error.account_required",
            defaultValue: "Account is required",
            bundle: .module
        )

        public static let errorDestinationAccountRequired = String(
            localized: "transactions.error.destination_account_required",
            defaultValue: "Destination account is required for transfers",
            bundle: .module
        )

        // Search
        public static let searchPlaceholder = String(
            localized: "transactions.search.placeholder",
            defaultValue: "Search transactions",
            bundle: .module
        )

        public static let searchButton = String(
            localized: "transactions.search.button",
            defaultValue: "Search",
            bundle: .module
        )

        public static let searchClear = String(
            localized: "transactions.search.clear",
            defaultValue: "Clear search",
            bundle: .module
        )

        public static let searchClose = String(
            localized: "transactions.search.close",
            defaultValue: "Close search",
            bundle: .module
        )

        /// "5 results": the summary card caption while searching.
        public static func searchResults(_ count: Int) -> String {
            String(
                localized: "transactions.search.results",
                defaultValue: "\(count) results",
                bundle: .module
            )
        }

        // Summary card
        public static let summaryIncome = String(
            localized: "transactions.summary.income",
            defaultValue: "Income",
            bundle: .module
        )

        public static let summaryExpenses = String(
            localized: "transactions.summary.expenses",
            defaultValue: "Expenses",
            bundle: .module
        )

        // Period switcher
        public static let periodPrevious = String(
            localized: "transactions.period.previous",
            defaultValue: "Previous period",
            bundle: .module
        )

        public static let periodNext = String(
            localized: "transactions.period.next",
            defaultValue: "Next period",
            bundle: .module
        )

        /// VoiceOver label of the collapsed title: "October 2026, −$1,840.25".
        public static func collapsedTitleAccessibility(period: String, total: String) -> String {
            let format = String(
                localized: "transactions.title.collapsedAccessibility",
                defaultValue: "%1$@, %2$@",
                bundle: .module
            )
            return String(format: format, period, total)
        }

        /// VoiceOver hint on the collapsed title (period and total).
        public static let scrollToTopHint = String(
            localized: "transactions.title.scrollToTopHint",
            defaultValue: "Scrolls to the top",
            bundle: .module
        )

        // MARK: - Apple Pay card account

        /// `account` is the account's name, `card` the card's name as Wallet sends it.
        public static func cardAccountTitle(account: String, card: String) -> String {
            let format = String(
                localized: "transactions.cardAccount.title",
                defaultValue: "Always use %1$@ for %2$@?",
                bundle: .module
            )
            return String(format: format, account, card)
        }

        public static func cardAccountMessage(card: String, account: String) -> String {
            let format = String(
                localized: "transactions.cardAccount.message",
                defaultValue: "Future Apple Pay payments with %1$@ will go to %2$@. You can change this in Settings › Apple Pay.",
                bundle: .module
            )
            return String(format: format, card, account)
        }

        public static let cardAccountAlwaysUse = String(
            localized: "transactions.cardAccount.alwaysUse",
            defaultValue: "Always Use",
            bundle: .module
        )

        public static let cardAccountOnlyThisTime = String(
            localized: "transactions.cardAccount.onlyThisTime",
            defaultValue: "Only This Time",
            bundle: .module
        )

        // MARK: - Repeat control and drafts row (recurring and Siri drafts)

        /// VoiceOver value of the ↻ button while Repeat is off.
        public static let repeatOff = String(
            localized: "recurring.repeat.off",
            defaultValue: "Off",
            bundle: .module
        )

        /// VoiceOver label of the ↻ glyph before a recurring draft's subtitle.
        public static let draftRepeats = String(
            localized: "recurring.draft.repeats",
            defaultValue: "Repeats",
            bundle: .module
        )

        /// VoiceOver label of the mic glyph before a Siri draft's subtitle.
        public static let draftFromSiri = String(
            localized: "recurring.draft.fromSiri",
            defaultValue: "From Siri",
            bundle: .module
        )

        /// VoiceOver label of the glyph before an Apple Pay draft's subtitle.
        public static let draftFromApplePay = String(
            localized: "recurring.draft.fromApplePay",
            defaultValue: "From Apple Pay",
            bundle: .module
        )

        /// "“Taxi to the airport”": the title of a Siri draft still being interpreted, in the
        /// language's quotation marks.
        public static func draftSpokenText(_ text: String) -> String {
            String(
                format: String(localized: "recurring.draft.spokenText", defaultValue: "“%@”", bundle: .module),
                text
            )
        }

        /// Subtitle of a Siri draft still being interpreted.
        public static let draftInterpreting = String(
            localized: "recurring.draft.interpreting",
            defaultValue: "Interpreting…",
            bundle: .module
        )

        /// Trailing swipe on a recurring draft: the occurrence is skipped, not generated again.
        public static let draftSkip = String(
            localized: "recurring.draft.skip",
            defaultValue: "Skip",
            bundle: .module
        )

        // MARK: - Apple Pay merchant category

        /// `category` is the category's name, `merchant` the merchant as Wallet sends it.
        public static func merchantCategoryTitle(category: String, merchant: String) -> String {
            let format = String(
                localized: "transactions.merchantCategory.title",
                defaultValue: "Always use %1$@ for %2$@?",
                bundle: .module
            )
            return String(format: format, category, merchant)
        }

        /// The merchant has no category yet.
        public static func merchantCategoryMessageNew(merchant: String, category: String) -> String {
            let format = String(
                localized: "transactions.merchantCategory.messageNew",
                defaultValue: "Future Apple Pay payments at %1$@ will get %2$@, for everyone in this space. You can change this in Settings › Apple Pay › Merchants.",
                bundle: .module
            )
            return String(format: format, merchant, category)
        }

        /// The merchant gets `current` now.
        public static func merchantCategoryMessageChange(
            merchant: String,
            current: String,
            category: String
        ) -> String {
            let format = String(
                localized: "transactions.merchantCategory.messageChange",
                defaultValue: "Payments at %1$@ get %2$@ now. Future Apple Pay payments there will get %3$@ instead, for everyone in this space.",
                bundle: .module
            )
            return String(format: format, merchant, current, category)
        }
    }
}
