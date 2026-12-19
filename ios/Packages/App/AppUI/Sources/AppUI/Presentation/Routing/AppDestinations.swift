import Analytics
import CoreDomain
import CoreUI
import CurrenciesApi
import FavoritesApi
import TransactionsApi

/// A change to `MainTabView`'s presented sheet.
enum SheetChange: Equatable {
    case keep
    case present(SheetDestination)
    case dismiss
}

enum SheetDestination: ViewAction {
    case transaction(destination: TransactionFormDestination)
    case favorite(destination: FavoritesDestination)
    case voice(destination: VoiceInputDestination)
    case account(destination: AccountFormDestination)
    /// The budget plan editor, opened from the Budget tab.
    case budgetEditor
    /// The Settings sheet opened by the gear button.
    case settings
    /// The sheet for a `.keep` file opened from outside the app (`IncomingFileCoordinator`).
    case incomingFile

    /// Forms hold unsaved input: an incoming file waits until they close.
    var holdsUnsavedInput: Bool {
        switch self {
        case .transaction, .favorite, .voice, .account, .budgetEditor: true
        case .settings, .incomingFile: false
        }
    }

    /// What happens to the presented sheet when the incoming-file flow has (or stops having) something to show.
    ///
    /// It replaces Settings or nothing, waits while a form with unsaved input is open, and closes when the
    /// flow is done.
    static func changeForIncomingFile(isActive: Bool, presented: SheetDestination?) -> SheetChange {
        guard isActive else { return presented == .incomingFile ? .dismiss : .keep }
        if presented == .incomingFile || presented?.holdsUnsavedInput == true { return .keep }
        return .present(.incomingFile)
    }

    var id: String {
        switch self {
        case .transaction(let destination):
            destination.id
        case .favorite(let destination):
            destination.id
        case .voice(let destination):
            destination.id
        case .account(let destination):
            destination.id
        case .budgetEditor:
            "budgetEditor"
        case .settings:
            "settings"
        case .incomingFile:
            "incomingFile"
        }
    }

    var analyticsScreen: AnalyticsScreen {
        switch self {
        case .transaction(let destination):
            destination.analyticsScreen
        case .favorite(let destination):
            destination.analyticsScreen
        case .voice(let destination):
            destination.analyticsScreen
        case .account(let destination):
            destination.analyticsScreen
        case .budgetEditor:
            .budgetEditor
        case .settings:
            .settings
        case .incomingFile:
            .incomingFile
        }
    }
}

enum TransactionsDestination: ViewAction {
    /// Transactions of exactly these categories (one category, or a category and its subcategories).
    case list(categoryIds: Set<String>, title: String, selectedPeriod: SelectedPeriod)

    var id: String {
        switch self {
        case let .list(categoryIds, _, _):
            "transactions.list.\(categoryIds.sorted().joined(separator: ","))"
        }
    }
}

/// The transaction form in all its variants. Presented as a sheet from the app root
/// via `\.sheetPresenter` rather than pushed, so it overlays the tab bar and
/// gets its own `NavigationPath` for the category/account pickers.
enum TransactionFormDestination: ViewAction {
    case add(prefill: AddTransactionPrefill?)
    case edit(id: String)
    case editDraft(id: String)
    case copy(id: String)
    /// A saved split (parent with children); opens the transaction form in split mode.
    case editGroup(id: String)

    var id: String {
        switch self {
        case .add:
            "transactions.add"
        case .edit(let id):
            "transactions.edit.\(id)"
        case .editDraft(let id):
            "transactions.editDraft.\(id)"
        case .copy(let id):
            "transactions.copy.\(id)"
        case .editGroup(let id):
            "transactions.editGroup.\(id)"
        }
    }
}

enum VoiceInputDestination: ViewAction {
    case record

    var id: String { "voiceInput.record" }
}

enum CurrenciesDestination: ViewAction {
    case detail(currency: Currency)

    var id: String {
        switch self {
        case .detail(let currency):
            "currencies.detail.\(currency.id)"
        }
        
    }
}

enum CategoriesDestination: ViewAction {
    case add(type: CategoryType)
    case edit(id: String)

    var id: String {
        switch self {
        case .add(let type):
            "categories.add.\(type.rawValue)"
        case .edit(let id):
            "categories.edit.\(id)"
        }
    }
}

/// Apple Pay screens, pushed inside the Settings sheet from Settings › Apple Pay.
enum WalletPaymentsDestination: ViewAction {
    case merchants

    var id: String {
        switch self {
        case .merchants: "merchants"
        }
    }
}

/// New / Edit Recurring, pushed inside the Settings sheet from Manage › Recurring.
enum RecurringRuleDestination: ViewAction {
    case add
    case edit(id: String)

    /// The rule to edit; nil for a new one.
    var ruleId: String? {
        switch self {
        case .add: nil
        case .edit(let id): id
        }
    }

    var id: String {
        switch self {
        case .add:
            "recurringRule.add"
        case .edit(let id):
            "recurringRule.edit.\(id)"
        }
    }
}

enum FavoritesDestination: ViewAction {
    case add(prefill: AddFavoritePrefill?)
    case addFromTransaction(id: String)
    case edit(id: String)

    var id: String {
        switch self {
        case .add:
            "favorites.add"
        case .addFromTransaction(let id):
            "favorites.addFromTransaction.\(id)"
        case .edit(let id):
            "favorites.edit.\(id)"
        }
    }
}

/// Favorites screens pushed inside a tab's stack, resolved by `FavoritesPushRouterModifier` on the
/// stack root.
enum FavoritesPushDestination: ViewAction {
    /// The full Favorites screen, from "All favorites" on Home.
    case allFavorites

    var id: String {
        switch self {
        case .allFavorites:
            "favorites.all"
        }
    }
}

/// The account form (add/edit). Presented as a sheet from the app root via
/// `\.sheetPresenter` rather than pushed, so it overlays the tab bar and
/// gets its own `NavigationPath` for the currency/icon/color pickers.
enum AccountFormDestination: ViewAction {
    case add
    case edit(id: String)

    var id: String {
        switch self {
        case .add:
            "accounts.add"
        case .edit(let id):
            "accounts.edit.\(id)"
        }
    }
}

// MARK: - Sheet dismissal analytics

extension TransactionFormDestination {
    /// The analytics screen reported when this sheet is dismissed. `.copy` reports
    /// as add (it creates a new transaction); edit variants report as edit.
    var analyticsScreen: AnalyticsScreen {
        switch self {
        case .add, .copy:
            .addTransaction
        case .edit, .editDraft:
            .editTransaction
        case .editGroup:
            .editGroupTransaction
        }
    }
}

extension FavoritesDestination {
    var analyticsScreen: AnalyticsScreen {
        switch self {
        case .add, .addFromTransaction:
            .addFavorite
        case .edit:
            .editFavorite
        }
    }
}

extension VoiceInputDestination {
    var analyticsScreen: AnalyticsScreen { .voiceInput }
}

extension AccountFormDestination {
    var analyticsScreen: AnalyticsScreen {
        switch self {
        case .add:
            .addAccount
        case .edit:
            .editAccount
        }
    }
}
