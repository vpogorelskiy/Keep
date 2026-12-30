import CoreUI

/// The actions of the Settings sheet.
public enum SettingsActions: ViewAction {
    case selectDefaultCurrency
    case openSharing
    case selectVoiceLanguage
    case selectTheme
    case selectUILanguage
    /// Settings › Privacy › Require: the App lock delay picker.
    case selectAppLockDelay
    case exportCSV
    case importCSV
    /// Former side-menu destinations, pushed inside the Settings sheet by the app's router.
    case openAccounts
    case openCategories
    case openCurrencies
    case openTags
    /// Manage › Recurring: the recurring rules, built by the Transactions views factory.
    case openRecurring
    /// Transactions › Apple Pay (iOS 27+), built by the WalletPayments views factory.
    case openApplePay
    case openAbout
    /// Developer-only screen that fills the store with random transactions or a fixture.
    case openAddTransactions
    case openDocumentRecoveryTools
    /// Developer-only screen with the data stores' facts, counts and content checksums.
    case openDataStoreInspector

    public var id: String {
        switch self {
        case .selectDefaultCurrency:
            return "selectDefaultCurrency"
        case .openSharing:
            return "openSharing"
        case .selectVoiceLanguage:
            return "selectVoiceLanguage"
        case .selectTheme:
            return "selectTheme"
        case .selectUILanguage:
            return "selectUILanguage"
        case .selectAppLockDelay:
            return "selectAppLockDelay"
        case .exportCSV:
            return "exportCSV"
        case .importCSV:
            return "importCSV"
        case .openAccounts:
            return "openAccounts"
        case .openCategories:
            return "openCategories"
        case .openCurrencies:
            return "openCurrencies"
        case .openTags:
            return "openTags"
        case .openRecurring:
            return "openRecurring"
        case .openApplePay:
            return "openApplePay"
        case .openAbout:
            return "openAbout"
        case .openAddTransactions:
            return "openAddTransactions"
        case .openDocumentRecoveryTools:
            return "openDocumentRecoveryTools"
        case .openDataStoreInspector:
            return "openDataStoreInspector"
        }
    }
}
