#if canImport(SkipFuse)
import SkipFuse
#endif
import AppLockApi
import Assets
import CoreUtilities
import CurrenciesApi
import Foundation
import HelpApi
import Observation
import SettingsApi
import StorageApi

/// Services `SettingsViewModel` needs, supplied by its views factory.
@MainActor
public protocol SettingsViewModelDeps {
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var appDateFormatter: AppDateFormatter { get }
    var appCalendar: AppCalendar { get }
    var setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase { get }
    var configureCloudSharingUseCase: ConfigureCloudSharingUseCase { get }
    var disableCloudSharingUseCase: DisableCloudSharingUseCase { get }
    var eraseDataUseCase: EraseDataUseCase { get }
    var seedDefaultDataUseCase: SeedDefaultDataUseCase { get }
    /// `nil` hides App lock.
    var appLockSettings: (any AppLockSettingsManaging)? { get }
    /// How many recurring rules there are, after every change (Manage › Recurring's value). The rules
    /// belong to Recurring, which Settings can't import; Integration provides it.
    func recurringRuleCounts() -> AsyncStream<Int>
    /// How many tags there are, after every change (Manage › Tags' value). Tags belong to the Tags
    /// feature, which Settings can't import; Integration provides it.
    func tagCounts() -> AsyncStream<Int>
    /// Developer › Preview Tips: the tips show again at their next trigger (Help, ADR 0062).
    var featureTipPreviewing: (any FeatureTipPreviewing)? { get }
    /// Sets the language the app starts in next time; `nil` follows the device.
    func setAppLanguage(_ identifier: String?)
}

#if !os(Android)
public extension SettingsViewModelDeps {
    /// Overrides the app's languages, which iOS reads at launch (ADR 0007).
    func setAppLanguage(_ identifier: String?) {
        guard let identifier else {
            UserDefaults.standard.removeObject(forKey: Constants.appleLanguagesKey)
            return
        }
        UserDefaults.standard.set([identifier], forKey: Constants.appleLanguagesKey)
    }
}

private enum Constants {
    static let appleLanguagesKey = "AppleLanguages"
}
#endif

@MainActor
@Observable
public final class SettingsViewModel {
    public typealias Deps = SettingsViewModelDeps

    // MARK: - Public Variables

    public var userName: String = "" {
        didSet {
            let trimmed = userName.trimmingCharacters(in: .whitespacesAndNewlines)
            userDefaultsStorage.sharingUserName = trimmed.isEmpty ? nil : trimmed
        }
    }

    public private(set) var cloudSharingStatus: CloudSharingStatus = .disabled

    // TODO(KEEP-188): Show the sharing status again, kept live.
    /// The Shared access row's value: Enabled while the app syncs to a linked file, Disabled while it
    /// uses its own storage. 1.0 doesn't show iCloud's sharing status (shared, joined, not shared): it
    /// was read only when Settings appeared and went stale after Invite People.
    public var sharedAccessValue: String {
        if case .disabled = cloudSharingStatus { return Strings.Settings.sharedAccessDisabled }
        return Strings.Settings.sharedAccessEnabled
    }
    public var currentTheme: AppColorScheme = .system
    public private(set) var currentDateFormat: AppDateFormat = .systemShort
    public private(set) var currentFirstWeekday: FirstWeekday = .system
    public var showLanguageRestartAlert: Bool = false

    public private(set) var isErasingData: Bool = false
    public private(set) var isAddingDefaultData: Bool = false

    /// App lock, read live from the controller (its state is observable).
    public var appLock: AppLockSettings { deps.appLockSettings?.settings ?? .off }

    var showsAppLock: Bool { deps.appLockSettings != nil }

    /// The value of Manage › Recurring: how many recurring rules there are; nil until known.
    public private(set) var recurringRuleCount: Int?

    /// The value of Manage › Tags: how many tags there are; nil until known.
    public private(set) var tagCount: Int?

    /// Developer › Preview Tips was tapped in this Settings session.
    public private(set) var isTipPreviewRequested = false

    /// The App lock delay, for the Require picker (`SettingsViewContext`).
    public var appLockDelay: AppLockDelay { appLock.delay }
    /// Transactions › Apple Pay: Wallet's transaction trigger needs iOS 27.
    public let showsApplePay: Bool
    /// General › Voice input language.
    let showsVoiceLanguage = SettingsViewModel.isVoiceInputAvailable

    var defaultCurrencyId: String {
        _ = storageRevision
        return userDefaultsStorage.defaultCurrencyId
    }

    /// Pinned currencies, shown as the value of Manage › Currencies.
    var pinnedCurrenciesCount: Int {
        _ = storageRevision
        let pinned = userDefaultsStorage.pinnedCurrencyIds ?? []
        return Set([userDefaultsStorage.defaultCurrencyId] + pinned).count
    }

    public var voiceRecognitionLanguageIdentifier: String? {
        _ = storageRevision
        return userDefaultsStorage.voiceRecognitionLanguage
    }

    /// Human-readable label for the current voice recognition language setting.
    public var voiceRecognitionLanguageLabel: String {
        _ = storageRevision
        guard let identifier = userDefaultsStorage.voiceRecognitionLanguage,
              !identifier.isEmpty else {
            return Strings.Common.voiceRecognitionLanguageDefault
        }
        return Locale.current.localizedString(forIdentifier: identifier) ?? identifier
    }

    // MARK: - Constructors

    /// Stores the deps and reads the cheap stored values, so the first frame isn't empty.
    ///
    /// The counts and streams are read by ``start()``, which the screen calls from `.task`.
    public init(
        deps: Deps,
        showsApplePay: Bool = SettingsViewModel.isApplePayAvailable
    ) {
        self.deps = deps
        self.showsApplePay = showsApplePay
        self.userDefaultsStorage = deps.userDefaultsStorage
        self.userName = deps.userDefaultsStorage.sharingUserName ?? ""
        self.cloudSharingStatus = Self.resolveCloudSharingStatus(from: userDefaultsStorage)
        self.currentTheme = deps.userDefaultsStorage.appColorScheme
        self.currentDateFormat = deps.appDateFormatter.format
        self.currentFirstWeekday = deps.appCalendar.firstWeekday
    }

    /// Whether this iOS has Wallet's transaction trigger for Shortcuts automations (iOS 27).
    nonisolated public static var isApplePayAvailable: Bool {
        #if os(Android)
        // Wallet and Shortcuts are Apple's.
        return false
        #else
        if #available(iOS 27, *) {
            return true
        }
        return false
        #endif
    }

    /// Whether the app has voice input on this platform.
    nonisolated static var isVoiceInputAvailable: Bool {
        #if os(Android)
        // TODO(KEEP-147): show the row with voice input.
        false
        #else
        true
        #endif
    }

    // MARK: - Start

    /// Follows the rule and tag counts until the calling task is cancelled. The screen calls it from
    /// `.task`, so it runs again each time Settings reappears.
    public func start() async {
        async let rulesFollowed: Void = followRuleCounts()
        async let tagsFollowed: Void = followTagCounts()
        _ = await (rulesFollowed, tagsFollowed)
    }

    // MARK: - Theme

    public func loadTheme() {
        currentTheme = userDefaultsStorage.appColorScheme
    }

    public func selectTheme(_ theme: AppColorScheme) {
        userDefaultsStorage.appColorScheme = theme
        currentTheme = theme
    }

    // MARK: - Date Format

    public func selectDateFormat(_ format: AppDateFormat) {
        deps.appDateFormatter.setFormat(format)
        currentDateFormat = format
    }

    /// `date` (today by default) rendered in `format`, shown as the option's preview.
    public func dateFormatPreview(_ format: AppDateFormat, date: Date = Date()) -> String {
        deps.appDateFormatter.string(fromDay: date, format: format)
    }

    // MARK: - First Day of Week

    /// System default, then the seven days from the device's first weekday.
    public var firstWeekdayOptions: [FirstWeekday] {
        [.system] + FirstWeekday.weekdays(in: Calendar.current)
    }

    /// The row's value: "System", or the chosen day.
    public var firstWeekdayValue: String {
        currentFirstWeekday == .system
            ? Strings.Settings.firstWeekdaySystemValue
            : firstWeekdayTitle(currentFirstWeekday)
    }

    public func selectFirstWeekday(_ firstWeekday: FirstWeekday) {
        deps.appCalendar.setFirstWeekday(firstWeekday)
        currentFirstWeekday = firstWeekday
    }

    /// "System default" or the day's name in the device language.
    public func firstWeekdayTitle(_ option: FirstWeekday) -> String {
        option == .system ? Strings.Settings.firstWeekdaySystem : option.name(in: Calendar.current) ?? ""
    }

    /// Under System default: the device's own first day, e.g. "Monday".
    public func firstWeekdaySubtitle(_ option: FirstWeekday) -> String? {
        guard option == .system else { return nil }
        return FirstWeekday(rawValue: Calendar.current.firstWeekday)?.name(in: Calendar.current)
    }

    // MARK: - UI Language

    public var currentUILanguageIdentifier: String? {
        _ = storageRevision
        return userDefaultsStorage.appUILanguage
    }

    public var currentUILanguageLabel: String {
        _ = storageRevision
        guard let id = userDefaultsStorage.appUILanguage, !id.isEmpty else {
            return Strings.Settings.uiLanguageSystemDefault
        }
        return Locale.current.localizedString(forIdentifier: id) ?? id
    }

    public func selectUILanguage(_ language: AppLanguage) {
        let identifier = language.id == AppLanguage.system.id ? nil : language.id
        deps.setAppLanguage(identifier)
        userDefaultsStorage.appUILanguage = identifier
        storageRevision &+= 1
        showLanguageRestartAlert = true
    }

    // MARK: - Voice Language

    public func setVoiceRecognitionLanguage(_ identifier: String?) {
        userDefaultsStorage.voiceRecognitionLanguage = identifier
        storageRevision &+= 1
    }

    public func setDefaultCurrencyId(_ id: String) {
        guard id != defaultCurrencyId else { return }

        Task { @MainActor in
            await deps.setDefaultCurrencyUseCase.execute(currencyId: id)
            storageRevision &+= 1
        }
    }

    /// Re-reads the currency values (default, pinned count) after returning from a Currencies screen.
    public func refreshCurrencyValues() {
        storageRevision &+= 1
    }

    // MARK: - App lock

    /// Re-reads App lock from the device: the passcode or Face ID may have changed in iOS Settings.
    public func refreshAppLock() {
        deps.appLockSettings?.refreshAvailability()
    }

    /// Turns App lock on or off; the system asks for Face ID, Touch ID or the passcode first.
    ///
    /// A cancelled prompt leaves the toggle as it was.
    public func setAppLockEnabled(_ isEnabled: Bool) async {
        let reason = isEnabled ? Strings.Settings.appLockTurnOnReason : Strings.Settings.appLockTurnOffReason
        _ = await deps.appLockSettings?.setEnabled(isEnabled, reason: reason)
    }

    public func selectAppLockDelay(_ delay: AppLockDelay) {
        deps.appLockSettings?.setDelay(delay)
    }

    /// Re-reads the link to the shared file.
    public func refreshCloudSharingStatus() {
        cloudSharingStatus = Self.resolveCloudSharingStatus(from: userDefaultsStorage)
    }

    public func configureSharing(folderURL: URL, fileName: String) async {
        do {
            try await deps.configureCloudSharingUseCase.execute(folderURL: folderURL, fileName: fileName)
            refreshCloudSharingStatus()
        } catch {
            Logger.shared.error("Failed to configure sharing: \(error.localizedDescription)")
        }
    }

    public func disableSharing() async {
        do {
            try await deps.disableCloudSharingUseCase.execute()
            refreshCloudSharingStatus()
        } catch {
            Logger.shared.error("Failed to disable sharing: \(error.localizedDescription)")
        }
    }

    // MARK: - Developer

    /// Developer › Preview Tips: "Split a receipt" shows the next time Add Transaction opens, "Hold + to
    /// speak" after the next new transaction (ADR 0062).
    public func previewTipsOnNextTrigger() {
        guard let featureTipPreviewing = deps.featureTipPreviewing else {
            Logger.shared.error("[SettingsViewModel] Preview Tips tapped without a tip previewer")
            return
        }
        featureTipPreviewing.previewOnNextTrigger()
        isTipPreviewRequested = true
    }

    // MARK: - Default Data

    /// Adds the default categories and accounts.
    @discardableResult
    public func addDefaultData() async -> SettingsActionResult {
        guard !isAddingDefaultData else { return .skipped }
        isAddingDefaultData = true
        defer { isAddingDefaultData = false }
        do {
            try await deps.seedDefaultDataUseCase.execute()
            return .succeeded
        } catch {
            Logger.shared.error("Seed default data failed: \(error)")
            return .failed
        }
    }

    // MARK: - Erase Data

    public func eraseAllData() async {
        guard !isErasingData else { return }
        isErasingData = true
        defer { isErasingData = false }
        do {
            try await deps.eraseDataUseCase.execute()
            refreshCloudSharingStatus()
        } catch {
            Logger.shared.error("Erase data failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    /// `deps.userDefaultsStorage` as a mutable existential, so its settable members can be written.
    @ObservationIgnored private var userDefaultsStorage: UserDefaultsStorageProtocol
    /// Bumped after a change the storage-derived values below must re-read; they read it, so views
    /// redraw then.
    private var storageRevision = 0
}

// MARK: - SettingsViewContext

extension SettingsViewModel: SettingsViewContext {}

/// Outcome of an in-place Settings action (Add default categories).
public enum SettingsActionResult: Equatable {
    /// The action ran and its changes were saved: confirm with a toast.
    case succeeded
    /// The action threw: tell the user it didn't happen.
    case failed
    /// The action was already running; this call did nothing.
    case skipped
}

// MARK: - Private Methods

private extension SettingsViewModel {
    func followRuleCounts() async {
        for await count in deps.recurringRuleCounts() {
            recurringRuleCount = count
        }
    }

    func followTagCounts() async {
        for await count in deps.tagCounts() {
            tagCount = count
        }
    }

    static func resolveCloudSharingStatus(from userDefaultsStorage: UserDefaultsStorageProtocol) -> CloudSharingStatus {
        // Android links to the picked document's address, iOS to a bookmark of the file.
        if let address: String = userDefaultsStorage.value(forKey: .sharedDocumentAddress),
           let documentURL = URL(string: address) {
            return .enabled(
                folderURL: documentURL.deletingLastPathComponent(),
                fileName: documentURL.lastPathComponent
            )
        }
        #if os(Android)
        return .disabled
        #else
        guard let bookmarkData: Data = userDefaultsStorage.value(forKey: .iCloudSharingBookmark) else {
            return .disabled
        }

        var isStale = false
        guard let fileURL = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else {
            return .disabled
        }

        let folderURL = fileURL.deletingLastPathComponent()
        return .enabled(folderURL: folderURL, fileName: fileURL.lastPathComponent)
        #endif
    }
}
