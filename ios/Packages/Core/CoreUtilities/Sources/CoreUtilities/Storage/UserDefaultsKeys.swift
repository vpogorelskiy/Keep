import Foundation

/// Type-safe keys for UserDefaults storage.
///
/// Centralizes all preference keys to avoid string duplication and typos.
public enum UserDefaultsKey: String {
    // MARK: - Last Used Entities

    case lastUsedAccountId = "lastUsedAccountId"

    case lastUsedCategoryId = "lastUsedCategoryId"

    case lastUsedProjectId = "lastUsedProjectId"

    // MARK: - App Preferences

    /// The user's answer to "Share usage statistics" (`AnalyticsConsent` raw value: "shared" or "not_shared");
    /// missing until they answer. Device-only, not synced (ADR 0050). The UI-test launch reset lists
    /// the same raw value in `UITestLaunchConfigurator` (CoreUI can't import CoreUtilities).
    case analyticsConsent = "analytics.consent"

    /// The user's default currency ID (e.g., "USD").
    case defaultCurrencyId = "defaultCurrencyId"

    /// The calendar day when currency rates were last updated (start of day).
    case currencyRatesLastUpdatedDate = "currencyRatesLastUpdatedDate"

    /// Pinned currency codes in pin order.
    case pinnedCurrencyIds

    /// Whether the first-launch currency pins have been added. They can follow pins made earlier.
    case currencyPinsSeeded

    /// "accountId|CODE" pairs already considered for auto-pinning, so a manual Unpin sticks.
    case seenAccountCurrencies

    /// Custom exchange rates keyed "BASE/CODE": units of BASE per 1 CODE. Device-only, not synced.
    case customExchangeRates

    case defaultAccountId = "defaultAccountId"

    /// The Accounts list's grouping (`AccountsGrouping` raw value in the Accounts package:
    /// "category", "type" or "currency"); an unknown or missing value means category. Device-only,
    /// not synced. The UI-test launch reset lists the same raw value in `UITestLaunchConfigurator`.
    case accountsGrouping = "accountsGrouping"

    /// Bookmark data for the user-selected iCloud Drive file (security-scoped).
    case iCloudSharingBookmark = "iCloudSharingBookmark"

    /// Address of the linked shared document on Android (a `content://` URI); iOS keeps a bookmark instead.
    case sharedDocumentAddress

    /// Last known name of the linked shared document on Android, for when its storage can't be asked.
    case sharedDocumentName

    /// User-visible name used for data sharing identification.
    case sharingUserName = "sharingUserName"

    /// BCP-47 locale identifier for voice recognition (e.g. "en-US"), or "default" to follow the device language.
    case voiceRecognitionLanguage = "voiceRecognitionLanguage"

    /// The app-wide color scheme preference (stored as raw string: "system", "light", or "dark").
    case appColorScheme = "appColorScheme"

    /// BCP-47 locale identifier for the UI language override (e.g. "de-DE"), or nil meaning "follow device language".
    case appUILanguage = "appUILanguage"

    /// User-selected date display format (`AppDateFormat` raw value).
    case appDateFormat = "appDateFormat"

    /// User-selected first day of the week (`FirstWeekday` raw value; 0 = follow the device).
    ///
    /// Device-only, not synced.
    case firstWeekday = "firstWeekday"

    /// Favorites screen layout, "grid" or "list" (`FavoritesScreen`, Home › All favorites). The UI-test launch reset lists
    /// the same raw value in `UITestLaunchConfigurator` (CoreUI can't import CoreUtilities).
    case favoritesLayout = "favorites.layout"

    /// The tab bar tab the user had open last (`AppTab` raw value, AppUI); the app opens on it.
    ///
    /// Device-only, not synced. The UI-test launch reset lists the same raw value in
    /// `UITestLaunchConfigurator` (CoreUI can't import CoreUtilities).
    case selectedTab = "app.selectedTab"

    /// Whether the default categories have been seeded on first launch.
    case initialSetupCompleted = "initialSetupCompleted"

    /// The Automerge document heads the local store last reflected.
    case documentReflectedHeads = "documentReflectedHeads"

    /// Total number of non-draft transactions created — used to trigger App Store review prompts.
    case appReviewTransactionsCreated = "appReviewTransactionsCreated"

    /// The transaction count at which the last review prompt was triggered (0 = never prompted).
    case appReviewLastRequestedAtCount = "appReviewLastRequestedAtCount"

    /// Most recently used tags, ordered most-recent first (capped; see RecordTagUsageUseCase).
    case recentTags = "recentTags"

    /// A donation went through on this device (ADR 0045). Unlocks nothing; hides the support card.
    case hasDonated = "hasDonated"

    /// When the support card started counting this device's transactions (`appReviewTransactionsCreated`):
    /// the first time Overview saw at least one. The card waits 14 days from it (ADR 0045).
    case supportCardCountingSince = "supportCard.countingSince"

    /// The one-time support card on Overview has been shown; it never shows again (ADR 0045).
    case supportCardShown = "supportCard.shown"

    /// Most recently used catalogue icon ids, ordered most-recent first (capped; see RecordIconUsageUseCase).
    case recentIcons

    // MARK: - Apple Pay payments

    /// Cards Wallet sent payments from, with their accounts (JSON). Device-only, not synced.
    case walletPaymentCards = "walletPayments.cards"

    /// Apple Pay setup progress (JSON): shortcut added, tested, automation opened, first payment.
    case applePaySetup = "walletPayments.setup"

    // MARK: - Category Ordering

    /// Ordered display order for categories: maps a category id to its index among its siblings.
    ///
    /// Roots share the `nil` parent scope; each parent's children order among themselves.
    case categoryOrder = "categoryOrder"

    /// Ids of categories whose subcategories are folded in the Categories list.
    case collapsedCategoryIds
}

// MARK: - Convenience Extensions

extension UserDefaultsStorageProtocol {
    /// Retrieves a value using a type-safe key.
    /// - Parameter key: The UserDefaultsKey to look up.
    /// - Returns: The value if it exists and can be cast to the expected type, nil otherwise.
    public func value<T>(forKey key: UserDefaultsKey) -> T? {
        value(forKey: key.rawValue)
    }

    /// Stores a value using a type-safe key.
    /// - Parameters:
    ///   - value: The value to store, or nil to remove.
    ///   - key: The UserDefaultsKey to associate with the value.
    public func set<T>(_ value: T?, forKey key: UserDefaultsKey) {
        set(value, forKey: key.rawValue)
    }

    /// Removes the value for the specified type-safe key.
    /// - Parameter key: The UserDefaultsKey to remove.
    public func remove(forKey key: UserDefaultsKey) {
        remove(forKey: key.rawValue)
    }

    // MARK: - Typed Accessors

    public var  lastUsedAccountId: String? {
        get { value(forKey: .lastUsedAccountId) }
        set { set(newValue, forKey: .lastUsedAccountId) }
    }

    public var lastUsedCategoryId: String? {
        get { value(forKey: .lastUsedCategoryId) }
        set { set(newValue, forKey: .lastUsedCategoryId) }
    }

    public var lastUsedProjectId: String? {
        get { value(forKey: .lastUsedProjectId) }
        set { set(newValue, forKey: .lastUsedProjectId) }
    }

    /// The user's default currency ID (e.g., "USD").
    public var defaultCurrencyId: String {
        get { value(forKey: .defaultCurrencyId) ?? "USD" }
        set { set(newValue.uppercased(), forKey: .defaultCurrencyId) }
    }

    /// Returns nil if the default currency has never been explicitly set.
    public var rawDefaultCurrencyId: String? {
        value(forKey: .defaultCurrencyId)
    }

    /// The calendar day when currency rates were last updated (start of day).
    public var currencyRatesLastUpdatedDate: Date? {
        get { value(forKey: .currencyRatesLastUpdatedDate) }
        set { set(newValue, forKey: .currencyRatesLastUpdatedDate) }
    }

    /// Pinned currency codes in pin order, or nil before anything was pinned.
    public var pinnedCurrencyIds: [String]? {
        get { value(forKey: .pinnedCurrencyIds) }
        nonmutating set { set(newValue, forKey: .pinnedCurrencyIds) }
    }

    /// Whether the first-launch currency pins have been added.
    public var currencyPinsSeeded: Bool {
        get { value(forKey: .currencyPinsSeeded) ?? false }
        nonmutating set { set(newValue, forKey: .currencyPinsSeeded) }
    }

    /// "accountId|CODE" pairs already considered for auto-pinning.
    public var seenAccountCurrencies: [String] {
        get { value(forKey: .seenAccountCurrencies) ?? [] }
        nonmutating set { set(newValue, forKey: .seenAccountCurrencies) }
    }

    /// Custom exchange rates keyed "BASE/CODE": units of BASE per 1 CODE.
    public var customExchangeRates: [String: Double] {
        get { value(forKey: .customExchangeRates) ?? [:] }
        nonmutating set { set(newValue, forKey: .customExchangeRates) }
    }

    public var defaultAccountId: String? {
        get { value(forKey: .defaultAccountId) }
        set { set(newValue, forKey: .defaultAccountId) }
    }

    /// The Accounts list's grouping as a raw string (`AccountsGrouping` lives in the Accounts
    /// package, which turns an unknown value into the category grouping).
    public var accountsGrouping: String? {
        get { value(forKey: .accountsGrouping) }
        set { set(newValue, forKey: .accountsGrouping) }
    }

    /// Bookmark data for the user-selected iCloud Drive file (security-scoped).
    public var iCloudSharingBookmark: Data? {
        get { value(forKey: .iCloudSharingBookmark) }
        set { set(newValue, forKey: .iCloudSharingBookmark) }
    }

    /// User-visible name used for data sharing identification.
    public var sharingUserName: String? {
        get { value(forKey: .sharingUserName) }
        set { set(newValue, forKey: .sharingUserName) }
    }

    /// BCP-47 locale identifier for voice recognition, or nil meaning "follow device language".
    public var voiceRecognitionLanguage: String? {
        get { value(forKey: .voiceRecognitionLanguage) }
        set { set(newValue, forKey: .voiceRecognitionLanguage) }
    }

    /// The app-wide color scheme preference, defaulting to `.system`.
    public var appColorScheme: AppColorScheme {
        get { (value(forKey: .appColorScheme) as String?).flatMap(AppColorScheme.init(rawValue:)) ?? .system }
        set { set(newValue.rawValue, forKey: .appColorScheme) }
    }

    /// The user-selected date display format, defaulting to `.systemShort`.
    public var appDateFormat: AppDateFormat {
        get { (value(forKey: .appDateFormat) as String?).flatMap(AppDateFormat.init(rawValue:)) ?? .systemShort }
        set { set(newValue.rawValue, forKey: .appDateFormat) }
    }

    /// The user-selected first day of the week, defaulting to `.system`. An unknown stored value
    /// also reads as `.system`.
    public var firstWeekday: FirstWeekday {
        get { (value(forKey: .firstWeekday) as Int?).flatMap(FirstWeekday.init(rawValue:)) ?? .system }
        nonmutating set { set(newValue.rawValue, forKey: .firstWeekday) }
    }

    /// BCP-47 locale identifier for the UI language override (e.g. "de-DE"), or nil meaning "follow device language".
    public var appUILanguage: String? {
        get { value(forKey: .appUILanguage) }
        set { set(newValue, forKey: .appUILanguage) }
    }

    /// The tab bar tab the user had open last (`AppTab` raw value), or nil before the first launch.
    public var selectedTab: String? {
        get { value(forKey: .selectedTab) }
        nonmutating set { set(newValue, forKey: .selectedTab) }
    }

    /// Whether the default categories have been seeded on first launch.
    public var initialSetupCompleted: Bool {
        get { value(forKey: .initialSetupCompleted) ?? false }
        set { set(newValue, forKey: .initialSetupCompleted) }
    }

    /// Total number of non-draft transactions created — used to trigger App Store review prompts.
    public var appReviewTransactionsCreated: Int {
        get { value(forKey: .appReviewTransactionsCreated) ?? 0 }
        set { set(newValue, forKey: .appReviewTransactionsCreated) }
    }

    /// The transaction count at which the last review prompt was triggered (0 = never prompted).
    public var appReviewLastRequestedAtCount: Int {
        get { value(forKey: .appReviewLastRequestedAtCount) ?? 0 }
        set { set(newValue, forKey: .appReviewLastRequestedAtCount) }
    }

    /// A donation went through on this device (ADR 0045). Unlocks nothing; hides the support card.
    public var hasDonated: Bool {
        get { value(forKey: .hasDonated) ?? false }
        set { set(newValue, forKey: .hasDonated) }
    }

    /// When the support card started counting this device's transactions (`nil` until Overview sees one).
    public var supportCardCountingSince: Date? {
        get { value(forKey: .supportCardCountingSince) }
        set { set(newValue, forKey: .supportCardCountingSince) }
    }

    /// The one-time support card on Overview has been shown.
    public var supportCardShown: Bool {
        get { value(forKey: .supportCardShown) ?? false }
        set { set(newValue, forKey: .supportCardShown) }
    }

    /// Most recently used tags, ordered most-recent first.
    public var recentTags: [String] {
        get { value(forKey: .recentTags) ?? [] }
        set { set(newValue, forKey: .recentTags) }
    }

    /// Most recently used catalogue icon ids, ordered most-recent first.
    public var recentIcons: [String] {
        get { value(forKey: .recentIcons) ?? [] }
        set { set(newValue, forKey: .recentIcons) }
    }

    /// Ordered display order for categories: maps a category id to its index among its siblings.
    ///
    /// Missing ids default to appending at the end (stable by name).
    public var categoryOrder: [String: Int] {
        get { value(forKey: .categoryOrder) ?? [:] }
        nonmutating set { set(newValue, forKey: .categoryOrder) }
    }

    /// Ids of categories whose subcategories are folded in the Categories list.
    public var collapsedCategoryIds: Set<String> {
        get { Set(value(forKey: .collapsedCategoryIds) as [String]? ?? []) }
        nonmutating set { set(newValue.sorted(), forKey: .collapsedCategoryIds) }
    }
}
