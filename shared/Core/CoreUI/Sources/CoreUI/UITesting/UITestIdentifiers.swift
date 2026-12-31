import Foundation

public enum UITestIdentifiers {
    public enum VoiceInput {
        public static let sheet = "voiceInput.sheet"
        public static let transcript = "voiceInput.transcript"
        public static let understanding = "voiceInput.understanding"
        public static let noSpeechCard = "voiceInput.noSpeechCard"
        public static let unavailableCard = "voiceInput.unavailableCard"
        public static let cancelButton = "voiceInput.cancelButton"
        public static let doneButton = "voiceInput.doneButton"
        public static let tryAgainButton = "voiceInput.tryAgainButton"
        public static let openSettingsButton = "voiceInput.openSettingsButton"
    }

    public enum TabBar {
        public static let home = "tabBar.home"
        public static let transactions = "tabBar.transactions"
        /// The invisible tap-target overlaying the middle tab bar slot — see `AddTabHitArea`.
        public static let add = "tabBar.add"
        /// The container of `AddTabHitArea`, hidden together with the tab bar.
        public static let addHitArea = "tabBar.addHitArea"
        public static let budget = "tabBar.budget"
        public static let overview = "tabBar.overview"
    }

    /// Toolbar buttons shared by every tab root (see `TabNavigationScreen`).
    public enum Navigation {
        /// Gear button in the top-left of every tab; opens the Settings sheet.
        public static let settingsButton = "navigation.settingsButton"
    }

    public enum Document {
        /// "Opening your data…" card covering the app while a file the user chose opens.
        public static let openingOverlay = "document.openingOverlay"
    }

    /// The sheet for a `.keep` file opened from outside the app.
    public enum IncomingFile {
        public static let primary = "incomingFile.primary"
        public static let secondary = "incomingFile.secondary"
        public static let close = "incomingFile.close"
    }

    /// Settings › Shared access and its sheets.
    public enum SharedAccess {
        public static let screen = "sharedAccess.screen"
        public static let shareSpace = "sharedAccess.shareSpace"
        public static let joinSpace = "sharedAccess.joinSpace"
        public static let statusCard = "sharedAccess.statusCard"
        public static let invitePeople = "sharedAccess.invitePeople"
        public static let showInFiles = "sharedAccess.showInFiles"
        public static let leave = "sharedAccess.leave"
        public static let confirmStop = "sharedAccess.confirmStop"
        public static let confirmShowInFiles = "sharedAccess.confirmShowInFiles"
        public static let spaceNameField = "sharedAccess.spaceNameField"
        public static let clearName = "sharedAccess.clearName"
        public static let share = "sharedAccess.share"
        public static let chooseLocation = "sharedAccess.chooseLocation"
        public static let closeSheet = "sharedAccess.closeSheet"
    }

    /// First-launch usage statistics question.
    public enum AnalyticsConsent {
        public static let screen = "analyticsConsent.screen"
        public static let share = "analyticsConsent.share"
        public static let notNow = "analyticsConsent.notNow"
    }

    public enum DocumentRecovery {
        public static let screen = "documentRecovery.screen"
        public static let feedback = "documentRecovery.feedback"
        public static let tryAgain = "documentRecovery.tryAgain"
        public static let useLocalStorage = "documentRecovery.useLocalStorage"
        public static let saveToNewFile = "documentRecovery.saveToNewFile"
        public static let openAnotherFile = "documentRecovery.openAnotherFile"
        public static let shareFile = "documentRecovery.shareFile"
        public static let done = "documentRecovery.done"
    }

    public enum Accounts {
        public static let list = "accounts.list"
        public static let netWorthCard = "accounts.netWorthCard"
        public static let addAccountRow = "accounts.addAccountRow"
        public static let swipeDelete = "accounts.swipeDelete"
        public static let menuButton = "accounts.menuButton"
        public static let nameField = "accounts.nameField"
        public static let typeRow = "accounts.typeRow"
        public static let currencyRow = "accounts.currencyRow"
        public static let iconRow = "accounts.iconRow"
        public static let initialBalanceField = "accounts.initialBalanceField"
        public static let includeInTotalToggle = "accounts.includeInTotalToggle"
        public static let saveButton = "accounts.saveButton"
        public static let defaultAccountToggle = "accounts.defaultAccountToggle"
        public static let deleteAccountButton = "accounts.deleteAccountButton"
        public static let typeOptionPrefix = "accounts.typeOption"
        public static let rowPrefix = "accounts.row"

        public static func row(name: String) -> String { "\(rowPrefix).\(name)" }
        /// A row of the account type picker; `type` is the `AccountType` raw value.
        public static func typeOption(_ type: String) -> String { "\(typeOptionPrefix).\(type)" }
    }

    public enum Transactions {
        public static let list = "transactions.list"
        public static let typeSegment = "transactions.typeSegment"
        public static let descriptionField = "transactions.descriptionField"
        public static let categoryRow = "transactions.categoryRow"
        public static let accountRow = "transactions.accountRow"
        public static let toAccountRow = "transactions.toAccountRow"
        public static let notesField = "transactions.notesField"
        public static let saveButton = "transactions.saveButton"
        public static let dateSwitcher = "transactions.dateSwitcher"
        public static let dateSwitcherPrevious = "transactions.dateSwitcher.previous"
        public static let dateSwitcherNext = "transactions.dateSwitcher.next"
        public static let searchField = "transactions.searchField"
        public static let searchButton = "transactions.searchButton"
        public static let searchClearButton = "transactions.searchClearButton"
        public static let searchCloseButton = "transactions.searchCloseButton"
        public static let summaryCard = "transactions.summaryCard"
        public static let navigationTitle = "transactions.navigationTitle"
        public static let swipeFavorite = "transactions.swipeFavorite"
        /// Trailing swipe: Delete.
        public static let swipeDelete = "transactions.swipeDelete"
        public static let rowPrefix = "transactions.row"
        /// Undo in the message shown after a delete.
        public static let undoButton = "transactions.undoButton"

        // MARK: - Add Transaction
        public static let dateButton = "transactions.dateButton"
        public static let fromAmount = "transactions.fromAmount"
        public static let toAmount = "transactions.toAmount"
        public static let tagsRow = "transactions.tagsRow"
        public static let tagsAddButton = "transactions.tagsAddButton"
        public static let noteRow = "transactions.noteRow"
        public static let favoriteButton = "transactions.favoriteButton"
        public static let favoriteSearchField = "transactions.favoriteSearchField"
        /// Favorite picker: "Remove name", shown while the transaction has a name.
        public static let favoriteClearButton = "transactions.favoriteClearButton"
        /// Favorite picker: "Use “…”" for a typed name that isn't a favorite yet.
        public static let favoriteAddButton = "transactions.favoriteAddButton"
        public static let favoritePickerEmptyState = "transactions.favoritePickerEmptyState"
        public static let favoriteRowPrefix = "transactions.favoriteRow"
        /// Transfer amount cards; tapping one moves keypad focus to it.
        public static let fromCard = "transactions.fromCard"
        public static let toCard = "transactions.toCard"
        /// Cross-currency rate line on the To card.
        public static let exchangeRate = "transactions.exchangeRate"
        /// Round split button left of the category button.
        public static let splitButton = "transactions.splitButton"
        /// ↻ next to the date in the header (Add, Edit, Copy; Expense and Income only).
        public static let repeatButton = "transactions.repeatButton"
        /// Trailing swipe on a recurring draft ("Skip"); other drafts and transactions show Delete.
        public static let swipeSkip = "transactions.swipeSkip"

        public static func favoriteRow(id: String) -> String { "\(favoriteRowPrefix).\(id)" }

        public static func row(amount: String) -> String { "\(rowPrefix).\(amount)" }
    }

    /// `AmountKeypadSheet` (CoreUI): Split's Receipt Total and Add Category, the Recurring form's Amount.
    ///
    /// The values predate the shared sheet (Split's), so the UI tests didn't change.
    public enum AmountSheet {
        public static let amount = "split.sheet.amount"
        public static let hint = "split.sheet.hint"
        public static let confirmButton = "split.sheet.confirmButton"
        public static let closeButton = "split.sheet.closeButton"
    }

    /// Split Transaction (the Add Transaction sheet in split mode) and its short sheets.
    public enum Split {
        public static let totalCard = "split.totalCard"
        public static let header = "split.header"
        public static let rowPrefix = "split.row"
        public static let assignRemainingRow = "split.assignRemainingRow"
        public static let overRow = "split.overRow"
        public static let setTotalButton = "split.setTotalButton"
        public static let addCategoryRow = "split.addCategoryRow"
        public static let sheetAmount = AmountSheet.amount
        public static let sheetConfirmButton = AmountSheet.confirmButton
        public static let sheetCloseButton = AmountSheet.closeButton

        public static func row(name: String) -> String { "\(rowPrefix).\(name)" }
    }

    /// The Repeat sheet over Add, Edit and Copy transaction, and the shared `RepeatSettingsSection` rows
    /// (also in the rule form).
    public enum Repeat {
        public static let closeButton = "repeat.closeButton"
        public static let confirmButton = "repeat.confirmButton"
        public static let frequencyMenu = "repeat.frequencyMenu"
        public static let intervalStepper = "repeat.intervalStepper"
        public static let endRepeatMenu = "repeat.endRepeatMenu"
        public static let endDatePicker = "repeat.endDatePicker"
        /// "Every month on the 16th. Next: 16 Dec."
        public static let summary = "repeat.summary"
        public static let createAsMenu = "repeat.createAsMenu"
        /// The Create as card's footnote (where the rule lives, what each occurrence becomes).
        public static let createAsFootnote = "repeat.createAsFootnote"
        /// "Keep from this transaction" switches (the Repeat sheet only; Account and Amount for Draft).
        public static let keepAccountToggle = "repeat.keepAccountToggle"
        public static let keepAmountToggle = "repeat.keepAmountToggle"
        public static let keepTagsToggle = "repeat.keepTagsToggle"
        /// The Keep card's footnote (what a switched-off field does).
        public static let keepFootnote = "repeat.keepFootnote"
        public static let remindToggle = "repeat.remindToggle"
        public static let reminderTimePicker = "repeat.reminderTimePicker"
        /// The reminder card's footnote, shown only for "Notifications are off".
        public static let optionsFootnote = "repeat.optionsFootnote"
    }

    /// Settings › Manage › Recurring and New / Edit Recurring. The schedule and options
    /// rows of the form use `Repeat`; its amount sheet uses `AmountSheet`.
    public enum Recurring {
        public static let list = "recurring.list"
        public static let addButton = "recurring.addButton"
        public static let emptyState = "recurring.emptyState"
        public static let endedSection = "recurring.endedSection"
        public static let footnote = "recurring.footnote"
        public static let swipeDelete = "recurring.swipeDelete"
        public static let rowPrefix = "recurring.row"
        /// A rule's row, by the name it shows.
        public static func row(name: String) -> String { "\(rowPrefix).\(name)" }

        public static let formCloseButton = "recurring.form.closeButton"
        public static let formConfirmButton = "recurring.form.confirmButton"
        public static let typeSegment = "recurring.form.typeSegment"
        public static let nameField = "recurring.form.nameField"
        public static let amountRow = "recurring.form.amountRow"
        public static let accountRow = "recurring.form.accountRow"
        /// ⓧ on the Account row of a draft rule: clears it to Any account (and the amount).
        public static let accountClearButton = "recurring.form.accountClearButton"
        /// "Choose an account to enter an amount." under the first card while there's no account.
        public static let accountFootnote = "recurring.form.accountFootnote"
        public static let categoryRow = "recurring.form.categoryRow"
        public static let tagsRow = "recurring.form.tagsRow"
        public static let startsPicker = "recurring.form.startsPicker"
        public static let deleteButton = "recurring.form.deleteButton"
    }

    /// `KeypadView` keys (Add Transaction and the split sheets).
    public enum Keypad {
        public static let prefix = "keypad"
        public static let delete = "\(prefix).delete"
        public static let decimalSeparator = "\(prefix).decimal"

        /// A digit key ("0"…"9").
        public static func key(_ digit: String) -> String { "\(prefix).\(digit)" }
    }

    public enum Favorites {
        /// The New Favorite tile (grid) or row (list); also the empty state.
        public static let newFavorite = "favorites.newFavorite"
        /// The "…" toolbar menu (View as Grid / List, Edit). Menu items have no identifiers (SwiftUI
        /// doesn't pass them to menu actions); UI tests find them by title.
        public static let moreButton = "favorites.moreButton"
        /// ✓ that ends edit mode.
        public static let doneButton = "favorites.doneButton"
        /// Add / Edit Favorite form: Expense / Income / Transfer.
        public static let typeSegment = "favorites.typeSegment"
        /// Add / Edit Favorite form: the Name field.
        public static let descriptionField = "favorites.descriptionField"
        /// Add / Edit Favorite form: the amount in the amount card ("Any amount" when empty).
        public static let amountValue = "favorites.amountValue"
        public static let clearAmountButton = "favorites.clearAmountButton"
        public static let accountRow = "favorites.accountRow"
        public static let toAccountRow = "favorites.toAccountRow"
        public static let categoryRow = "favorites.categoryRow"
        public static let tagsRow = "favorites.tagsRow"
        public static let tagsAddButton = "favorites.tagsAddButton"
        public static let saveButton = "favorites.saveButton"
        /// Add / Edit Favorite form: Delete (edit only).
        public static let deleteFavoriteButton = "favorites.deleteFavoriteButton"
        public static let rowPrefix = "favorites.row"
        public static let list = "favorites.list"

        public static func row(name: String) -> String { "\(rowPrefix).\(name)" }
        /// The delete badge on a grid tile in edit mode.
        public static func deleteButton(name: String) -> String { "\(rowPrefix).\(name).delete" }
    }

    /// The Home tab: favorites, This month and Balance.
    public enum Home {
        public static let screen = "home.screen"
        public static let favoritesSection = "home.favoritesSection"
        /// "All favorites" in the Favorites header: pushes the Favorites screen.
        public static let allFavoritesButton = "home.allFavoritesButton"
        /// The New Favorite tile after fewer than 9 favorites.
        public static let newFavorite = "home.newFavorite"
        /// The "Add your first favorite" row, shown without favorites.
        public static let addFirstFavorite = "home.addFirstFavorite"
        public static let monthSection = "home.monthSection"
        /// The This month card: switches to the Budget tab.
        public static let monthCard = "home.monthCard"
        /// "Plan your month" under the card without a plan: opens the plan editor.
        public static let planYourMonthButton = "home.planYourMonthButton"
        public static let balanceSection = "home.balanceSection"
        /// The Balance card: pushes Accounts.
        public static let balanceCard = "home.balanceCard"

        /// A favorite tile on Home; distinct from the Favorites screen's, which can be pushed on top.
        public static func favorite(name: String) -> String { "home.favorite.\(name)" }
    }

    public enum Budget {
        public static let screen = "budget.screen"
        public static let dateSwitcher = "budget.dateSwitcher"
        public static let dateSwitcherPrevious = "budget.dateSwitcher.previous"
        public static let dateSwitcherNext = "budget.dateSwitcher.next"
        public static let dateSwitcherTitle = "budget.dateSwitcher.title"
        public static let editPlanButton = "budget.editPlanButton"
        public static let spendingCard = "budget.spendingCard"
        public static let incomeCard = "budget.incomeCard"
        public static let savingsCard = "budget.savingsCard"
        public static let linesList = "budget.linesList"
        public static let planCard = "budget.planCard"
        public static let createPlanButton = "budget.createPlanButton"

        public static func line(_ id: String) -> String { "budget.line.\(id)" }
    }

    public enum BudgetEditor {
        public static let closeButton = "budgetEditor.closeButton"
        public static let saveButton = "budgetEditor.saveButton"
        public static let incomeField = "budgetEditor.incomeField"
        public static let summary = "budgetEditor.summary"
        public static let addCategoryButton = "budgetEditor.addCategoryButton"
        public static let everythingElseRow = "budgetEditor.everythingElseRow"
        public static let deletePlanButton = "budgetEditor.deletePlanButton"
        public static let amountSheet = "budgetEditor.amountSheet"
        public static let amountSheetDone = "budgetEditor.amountSheet.done"
        public static let amountSheetClose = "budgetEditor.amountSheet.close"

        public static func line(_ id: String) -> String { "budgetEditor.line.\(id)" }
        public static func deleteLine(_ id: String) -> String { "budgetEditor.line.\(id).delete" }
    }

    public enum BudgetCategoryPicker {
        public static let list = "budgetCategoryPicker.list"
        public static let addButton = "budgetCategoryPicker.addButton"

        public static func row(_ id: String) -> String { "budgetCategoryPicker.row.\(id)" }
    }

    /// The period switcher's menu and Custom popover (`PeriodSwitcherControl`), on Transactions and Overview.
    public enum PeriodSwitcher {
        public static let customPopover = "periodSwitcher.customPopover"
        public static let customFrom = "periodSwitcher.customPopover.from"
        public static let customTo = "periodSwitcher.customPopover.to"
        public static let customCancel = "periodSwitcher.customPopover.cancel"
        public static let customApply = "periodSwitcher.customPopover.apply"

        /// A menu option, by `DatePeriod` raw value ("Day", "Week", "Month", "Year", "Custom", "AllTime").
        public static func option(_ rawValue: String) -> String { "periodSwitcher.option.\(rawValue)" }
    }

    public enum Overview {
        public static let dateSwitcher = "overview.dateSwitcher"
        public static let dateSwitcherPrevious = "overview.dateSwitcher.previous"
        public static let dateSwitcherNext = "overview.dateSwitcher.next"
        public static let dateSwitcherTitle = "overview.dateSwitcher.title"
        public static let list = "overview.list"
        public static let emptyState = "overview.emptyState"
        public static let typePicker = "overview.typePicker"
        public static let donutChart = "overview.donutChart"
        /// The donut's center text: the period total, or the selected slice's name, amount and share.
        public static let donutCenter = "overview.donutCenter"
        /// The grouped "Other" slice.
        public static let donutSliceOther = "overview.donutSlice.other"
        public static let lineChart = "overview.lineChart"
        public static let trendsList = "overview.trendsList"
        public static let chartModeToggle = "overview.chartModeToggle"
        public static let noSubcategoryRow = "overview.noSubcategoryRow"
        public static let showAllTransactions = "overview.showAllTransactions"
        public static let categoryRowPrefix = "overview.categoryRow"
        public static let donutSlicePrefix = "overview.donutSlice"
        public static let trendTogglePrefix = "overview.trendToggle"

        public static func categoryRow(name: String) -> String { "\(categoryRowPrefix).\(name)" }
        /// A category's donut slice, by category name (a drill-down's own-spending slice: "No subcategory").
        public static func donutSlice(name: String) -> String { "\(donutSlicePrefix).\(name)" }
        /// - Parameter line: the trend line's stable id (`income`, `expense`, `cashFlow`, `balance`).
        public static func trendToggle(line: String) -> String { "\(trendTogglePrefix).\(line)" }
    }

    public enum Categories {
        public static let list = "categories.list"
        public static let addButton = "categories.addButton"
        public static let reorderButton = "categories.reorderButton"
        public static let searchField = "categories.searchField"
        public static let deleteConfirmation = "categories.deleteConfirmation"
        public static let destinationList = "categories.destinationList"
        public static let cancelDeleteButton = "categories.cancelDeleteButton"
        public static let deleteButton = "categories.deleteButton"
        public static let formDeleteButton = "categories.formDeleteButton"
        public static let moveTransactions = "categories.moveTransactions"
        public static let leaveUncategorized = "categories.leaveUncategorized"
        public static let undoButton = "categories.undoButton"
        public static let parentNoneRow = "categories.parentNoneRow"
        public static let parentSearchField = "categories.parentSearchField"
        public static let immutableTypeRow = "categories.immutableTypeRow"
        public static func collapse(id: String) -> String { "categories.collapse.\(id)" }
        public static func destinationRow(name: String) -> String { "categories.destinationRow.\(name)" }
        public static let doneButton = "categories.doneButton"
        public static let emptyStateCTA = "categories.emptyStateCTA"
        public static let nameField = "categories.nameField"
        public static let parentRow = "categories.parentRow"
        public static let iconRow = "categories.iconRow"
        public static let saveButton = "categories.saveButton"
        public static let rowPrefix = "categories.row"
        public static let typeRow = "categories.typeRow"
        public static let typePicker = "categories.typePicker"

        public static func row(name: String) -> String { "\(rowPrefix).\(name)" }
    }

    public enum Currencies {
        public static let searchField = "currencies.searchField"
        public static let list = "currencies.list"
        public static let details = "currencies.details"
        public static let rateValue = "currencies.rateValue"
        public static let rateField = "currencies.rateField"
        public static let customRateToggle = "currencies.customRateToggle"
        public static let pinToggle = "currencies.pinToggle"
        public static let makeDefaultToggle = "currencies.makeDefaultToggle"
        public static let saveButton = "currencies.saveButton"
        public static let defaultCurrencyRow = "currencies.defaultCurrencyRow"
        public static let rowPrefix = "currencies.row"

        public static func row(code: String) -> String { "\(rowPrefix).\(code)" }
    }

    /// Settings › Apple Pay.
    public enum ApplePay {
        public static let screen = "applePay.screen"
        /// A setup step's row by `ApplePaySetupItem` raw value.
        public static func step(_ id: String) -> String { "applePay.step.\(id)" }
        /// A setup step's button by `ApplePaySetupItem` raw value.
        public static func stepButton(_ id: String) -> String { "applePay.stepButton.\(id)" }
        /// A card's account picker by card name.
        public static func cardPicker(_ name: String) -> String { "applePay.cardPicker.\(name)" }
        public static let merchantsRow = "applePay.merchantsRow"
        public static let merchantsList = "applePay.merchants.list"
        public static let merchantsEmpty = "applePay.merchants.empty"
        /// A merchant's row by its name as Wallet sent it.
        public static func merchantRow(_ merchant: String) -> String { "applePay.merchant.\(merchant)" }
        public static let merchantSwipeDelete = "applePay.merchant.swipeDelete"
    }

    public enum Settings {
        public static let list = "settings.list"
        public static let themeRow = "settings.themeRow"
        public static let dateFormatRow = "settings.dateFormatRow"
        public static let dateFormatPicker = "settings.dateFormatPicker"
        public static let dateFormatOptionPrefix = "settings.dateFormatOption"
        public static func dateFormatOption(_ id: String) -> String { "\(dateFormatOptionPrefix).\(id)" }
        public static let firstWeekdayRow = "settings.firstWeekdayRow"
        public static let firstWeekdayPicker = "settings.firstWeekdayPicker"
        /// An option by `FirstWeekday` raw value (0 = System default, 1 = Sunday … 7 = Saturday).
        public static func firstWeekdayOption(_ rawValue: Int) -> String { "settings.firstWeekdayOption.\(rawValue)" }
        public static let defaultCurrencyRow = "settings.defaultCurrencyRow"
        public static let appLanguageRow = "settings.appLanguageRow"
        public static let exportCSVRow = "settings.exportCSVRow"
        public static let importCSVRow = "settings.importCSVRow"
        public static let voiceLanguageRow = "settings.voiceLanguageRow"
        public static let addDefaultDataRow = "settings.addDefaultDataRow"
        public static let eraseDataRow = "settings.eraseDataRow"
        public static let sharingRow = "settings.sharingRow"
        public static let accountsRow = "settings.accountsRow"
        public static let categoriesRow = "settings.categoriesRow"
        public static let currenciesRow = "settings.currenciesRow"
        public static let tagsRow = "settings.tagsRow"
        public static let recurringRow = "settings.recurringRow"
        /// Transactions › Apple Pay (iOS 27+).
        public static let applePayRow = "settings.applePayRow"
        /// The card at the top of Settings; opens About.
        public static let headerCard = "settings.headerCard"
        public static let supportAppRow = "settings.supportAppRow"
        public static let rateAppRow = "settings.rateAppRow"
        public static let appLockToggle = "settings.appLockToggle"
        public static let appLockDelayRow = "settings.appLockDelayRow"
        public static let appLockFootnote = "settings.appLockFootnote"
        public static let appLockDelayPicker = "settings.appLockDelayPicker"
        public static func appLockDelayOption(_ id: String) -> String { "settings.appLockDelayOption.\(id)" }
        /// Settings › Developer › Preview Tips.
        public static let previewTipsRow = "settings.previewTipsRow"
    }

    /// The lock screen and the app-switcher privacy cover (App lock, ADR 0035).
    public enum AppLock {
        public static let screen = "appLock.screen"
        public static let unlockButton = "appLock.unlockButton"
        public static let privacyCover = "appLock.privacyCover"
    }

    /// The donation sheet (Support Keep).
    public enum Donation {
        public static let root = "donation.root"
        public static let closeButton = "donation.closeButton"
        public static let tierPrefix = "donation.tier"
        public static let stepper = "donation.stepper"
        public static let customButton = "donation.customButton"
        public static let message = "donation.message"
        public static let unavailable = "donation.unavailable"
        public static let tryAgain = "donation.tryAgain"
        public static let thankYou = "donation.thankYou"
        public static let done = "donation.done"

        /// A tier row, by its product ID.
        public static func tier(_ productId: String) -> String { "\(tierPrefix).\(productId)" }
    }

    /// The one-time support card at the top of Overview.
    public enum SupportCard {
        public static let root = "supportCard.root"
        public static let supportButton = "supportCard.supportButton"
        public static let dismissButton = "supportCard.dismissButton"
    }

    /// About screen (Settings → header card) and its Open-source libraries screens.
    public enum About {
        public static let list = "about.list"
        public static let version = "about.version"
        public static let contactRow = "about.contactRow"
        public static let shareRow = "about.shareRow"
        public static let supportAppRow = "about.supportAppRow"
        public static let usageStatisticsToggle = "about.usageStatisticsToggle"
        public static let privacyPolicyRow = "about.privacyPolicyRow"
        public static let termsOfUseRow = "about.termsOfUseRow"
        public static let icons8Row = "about.icons8Row"
        public static let openSourceLibrariesRow = "about.openSourceLibrariesRow"
        public static let librariesList = "about.librariesList"
        public static let licenseText = "about.licenseText"
        public static let libraryRowPrefix = "about.libraryRow"

        public static func libraryRow(id: String) -> String { "\(libraryRowPrefix).\(id)" }
    }

    public enum Export {
        public static let screen = "export.screen"
        public static let period = "export.period"
        public static let fromDate = "export.fromDate"
        public static let toDate = "export.toDate"
        public static let count = "export.count"
        public static let dates = "export.dates"
        public static let emptyMessage = "export.emptyMessage"
        public static let exportButton = "export.exportButton"
    }

    public enum Import {
        public static let startScreen = "import.startScreen"
        public static let problemCard = "import.problemCard"
        public static let templateRow = "import.templateRow"
        public static let chooseFileButton = "import.chooseFileButton"
        public static let reviewScreen = "import.reviewScreen"
        public static let fileCard = "import.fileCard"
        public static let newAccountsToggle = "import.newAccountsToggle"
        public static let newCategoriesToggle = "import.newCategoriesToggle"
        public static let duplicatesChoice = "import.duplicatesChoice"
        public static let reviewDuplicatesRow = "import.reviewDuplicatesRow"
        public static let problemsRow = "import.problemsRow"
        public static let importButton = "import.importButton"
        public static let duplicatesScreen = "import.duplicatesScreen"
        public static func pairChoice(row: Int) -> String { "import.pairChoice.\(row)" }
        public static let issuesScreen = "import.issuesScreen"
        public static let saveIssuesButton = "import.saveIssuesButton"
        public static let progressScreen = "import.progressScreen"
        public static let progressCount = "import.progressCount"
        public static let cancelButton = "import.cancelButton"
        public static let resultScreen = "import.resultScreen"
        public static let resultTitle = "import.resultTitle"
        public static let resultIssuesRow = "import.resultIssuesRow"
        public static let doneButton = "import.doneButton"
    }

    /// Settings › Tags and the tag picker.
    public enum Tags {
        public static let list = "tags.list"
        public static let pickerList = "tags.pickerList"
        public static let addButton = "tags.addButton"
        public static let addRow = "tags.addRow"
        public static let nameField = "tags.nameField"
        public static let emptyState = "tags.emptyState"
        public static let emptyStateCTA = "tags.emptyStateCTA"
        public static let deleteConfirmButton = "tags.deleteConfirmButton"
        public static let deleteCloseButton = "tags.deleteCloseButton"
        public static let undoButton = "tags.undoButton"
        public static let closeButton = "tags.closeButton"
        public static let confirmButton = "tags.confirmButton"
        public static func row(_ name: String) -> String { "tags.row.\(name)" }
    }

    /// Developer-only "Add Transactions" screen (Settings → Developer).
    public enum DevAddTransactions {
        public static let row = "devAddTransactions.row"
        public static let countField = "devAddTransactions.countField"
        public static let minValueField = "devAddTransactions.minValueField"
        public static let maxValueField = "devAddTransactions.maxValueField"
        public static let startDatePicker = "devAddTransactions.startDatePicker"
        public static let endDatePicker = "devAddTransactions.endDatePicker"
        public static let tagsField = "devAddTransactions.tagsField"
        public static let incomesToggle = "devAddTransactions.incomesToggle"
        public static let expensesToggle = "devAddTransactions.expensesToggle"
        public static let transfersToggle = "devAddTransactions.transfersToggle"
        public static let splitsToggle = "devAddTransactions.splitsToggle"
        public static let createButton = "devAddTransactions.createButton"
        public static let fixtureNameField = "devAddTransactions.fixtureNameField"
        public static let loadFixtureButton = "devAddTransactions.loadFixtureButton"
    }

    public enum DesignSystemGallery {
        public static let root = "designSystemGallery.root"
        public static let darkToggle = "designSystemGallery.darkToggle"
    }

    public enum IconPicker {
        public static let sheet = "iconPicker.sheet"
        public static let closeButton = "iconPicker.closeButton"
        public static let confirmButton = "iconPicker.confirmButton"
        public static let preview = "iconPicker.preview"
        public static let searchField = "iconPicker.searchField"
        public static let resultsHeader = "iconPicker.resultsHeader"
        public static let emptyState = "iconPicker.emptyState"
        /// Followed by the section: `iconPicker.chip.food`, `iconPicker.chip.suggested`.
        public static let chipPrefix = "iconPicker.chip."
        /// Followed by the icon id: `iconPicker.tile.salad`. An icon can appear in several sections.
        public static let tilePrefix = "iconPicker.tile."
        /// Followed by the section: `iconPicker.section.recent`, `iconPicker.section.food`.
        public static let sectionPrefix = "iconPicker.section."

        public static func tile(_ iconId: String) -> String { tilePrefix + iconId }
    }
}
