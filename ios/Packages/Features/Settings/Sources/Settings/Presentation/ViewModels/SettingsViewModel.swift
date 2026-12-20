import AppLockApi
import Assets
import Combine
import CoreUtilities
import CurrenciesApi
import FactoryKit
import Foundation
import HelpApi
import SettingsApi
import StorageApi

public final class SettingsViewModel: ObservableObject {
    @Injected(\.userDefaultsStorage) private var userDefaultsStorage: UserDefaultsStorageProtocol
    @Injected(\.appDateFormatter) private var appDateFormatter: AppDateFormatter
    @Injected(\.appCalendar)
    private var appCalendar: AppCalendar
    private let setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase
    private let configureCloudSharingUseCase: ConfigureCloudSharingUseCase
    private let disableCloudSharingUseCase: DisableCloudSharingUseCase
    private let eraseDataUseCase: EraseDataUseCase
    private let seedDefaultDataUseCase: SeedDefaultDataUseCase
    private let appLockSettings: any AppLockSettingsManaging
    private var recurringRuleCountCancellable: AnyCancellable?
    private var tagCountCancellable: AnyCancellable?
    private let featureTipPreviewing: (any FeatureTipPreviewing)?

    @Published public var userName: String = "" {
        didSet {
            let trimmed = userName.trimmingCharacters(in: .whitespacesAndNewlines)
            userDefaultsStorage.sharingUserName = trimmed.isEmpty ? nil : trimmed
        }
    }

    @Published public private(set) var cloudSharingStatus: CloudSharingStatus = .disabled

    // TODO(KEEP-188): Show the sharing status again, kept live.
    /// The Shared access row's value: Enabled while the app syncs to a linked file, Disabled while it
    /// uses its own storage. 1.0 doesn't show iCloud's sharing status (shared, joined, not shared): it
    /// was read only when Settings appeared and went stale after Invite People.
    public var sharedAccessValue: String {
        if case .disabled = cloudSharingStatus { return Strings.Settings.sharedAccessDisabled }
        return Strings.Settings.sharedAccessEnabled
    }
    @Published public var currentTheme: AppColorScheme = .system
    @Published public private(set) var currentDateFormat: AppDateFormat = .systemShort
    @Published public private(set) var currentFirstWeekday: FirstWeekday = .system
    @Published public var showLanguageRestartAlert: Bool = false

    @Published public private(set) var isErasingData: Bool = false
    @Published public private(set) var isAddingDefaultData: Bool = false

    /// App lock, copied from `appLockSettings` by `refreshAppLock()` and after every change.
    @Published public private(set) var appLock: AppLockSettings = .off

    /// The value of Manage › Recurring: how many recurring rules there are; nil until known.
    @Published public private(set) var recurringRuleCount: Int?

    /// The value of Manage › Tags: how many tags there are; nil until known.
    @Published public private(set) var tagCount: Int?

    /// Developer › Preview Tips was tapped in this Settings session.
    @Published public private(set) var isTipPreviewRequested = false

    /// The App lock delay, for the Require picker (`SettingsViewContext`).
    public var appLockDelay: AppLockDelay { appLock.delay }
    /// Transactions › Apple Pay: Wallet's transaction trigger needs iOS 27.
    public let showsApplePay: Bool
    var defaultCurrencyId: String { userDefaultsStorage.defaultCurrencyId }

    /// Pinned currencies, shown as the value of Manage › Currencies.
    var pinnedCurrenciesCount: Int {
        Set([defaultCurrencyId] + (userDefaultsStorage.pinnedCurrencyIds ?? [])).count
    }

    public var voiceRecognitionLanguageIdentifier: String? {
        userDefaultsStorage.voiceRecognitionLanguage
    }

    /// Human-readable label for the current voice recognition language setting.
    public var voiceRecognitionLanguageLabel: String {
        guard let identifier = userDefaultsStorage.voiceRecognitionLanguage,
              !identifier.isEmpty else {
            return Strings.Common.voiceRecognitionLanguageDefault
        }
        return Locale.current.localizedString(forIdentifier: identifier) ?? identifier
    }

    public init(
        setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase,
        configureCloudSharingUseCase: ConfigureCloudSharingUseCase,
        disableCloudSharingUseCase: DisableCloudSharingUseCase,
        eraseDataUseCase: EraseDataUseCase,
        seedDefaultDataUseCase: SeedDefaultDataUseCase,
        appLockSettings: any AppLockSettingsManaging,
        recurringRuleCount: AnyPublisher<Int, Never> = Empty().eraseToAnyPublisher(),
        tagCount: AnyPublisher<Int, Never> = Empty().eraseToAnyPublisher(),
        featureTipPreviewing: (any FeatureTipPreviewing)? = nil,
        showsApplePay: Bool = SettingsViewModel.isApplePayAvailable
    ) {
        self.featureTipPreviewing = featureTipPreviewing
        self.showsApplePay = showsApplePay
        self.setDefaultCurrencyUseCase = setDefaultCurrencyUseCase
        self.configureCloudSharingUseCase = configureCloudSharingUseCase
        self.disableCloudSharingUseCase = disableCloudSharingUseCase
        self.eraseDataUseCase = eraseDataUseCase
        self.seedDefaultDataUseCase = seedDefaultDataUseCase
        self.appLockSettings = appLockSettings
        self.userName = UserDefaultsStorage().sharingUserName ?? ""

        cloudSharingStatus = Self.resolveCloudSharingStatus(from: userDefaultsStorage)
        loadTheme()
        currentDateFormat = appDateFormatter.format
        currentFirstWeekday = appCalendar.firstWeekday
        recurringRuleCountCancellable = recurringRuleCount
            .receive(on: DispatchQueue.main)
            .sink { [weak self] count in self?.recurringRuleCount = count }
        tagCountCancellable = tagCount
            .receive(on: DispatchQueue.main)
            .sink { [weak self] count in self?.tagCount = count }
    }

    /// Whether this iOS has Wallet's transaction trigger for Shortcuts automations (iOS 27).
    public static var isApplePayAvailable: Bool {
        if #available(iOS 27, *) {
            return true
        }
        return false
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
        appDateFormatter.setFormat(format)
        currentDateFormat = format
    }

    /// `date` (today by default) rendered in `format`, shown as the option's preview.
    public func dateFormatPreview(_ format: AppDateFormat, date: Date = Date()) -> String {
        appDateFormatter.string(fromDay: date, format: format)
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

    @MainActor
    public func selectFirstWeekday(_ firstWeekday: FirstWeekday) {
        appCalendar.setFirstWeekday(firstWeekday)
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
        userDefaultsStorage.appUILanguage
    }

    public var currentUILanguageLabel: String {
        guard let id = userDefaultsStorage.appUILanguage, !id.isEmpty else {
            return Strings.Settings.uiLanguageSystemDefault
        }
        return Locale.current.localizedString(forIdentifier: id) ?? id
    }

    public func selectUILanguage(_ language: AppLanguage) {
        if language.id == AppLanguage.system.id {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            userDefaultsStorage.appUILanguage = nil
        } else {
            UserDefaults.standard.set([language.id], forKey: "AppleLanguages")
            userDefaultsStorage.appUILanguage = language.id
        }
        showLanguageRestartAlert = true
    }

    // MARK: - Voice Language

    public func setVoiceRecognitionLanguage(_ identifier: String?) {
        objectWillChange.send()
        userDefaultsStorage.voiceRecognitionLanguage = identifier
    }

    public func setDefaultCurrencyId(_ id: String) {
        guard id != defaultCurrencyId else { return }

        Task { @MainActor in
            await setDefaultCurrencyUseCase.execute(currencyId: id)
            objectWillChange.send()
        }
    }

    /// Re-reads the currency values (default, pinned count) after returning from a Currencies screen.
    public func refreshCurrencyValues() {
        objectWillChange.send()
    }

    // MARK: - App lock

    /// Re-reads App lock from the device: the passcode or Face ID may have changed in iOS Settings.
    @MainActor
    public func refreshAppLock() {
        appLockSettings.refreshAvailability()
        copyAppLockState()
    }

    /// Turns App lock on or off; the system asks for Face ID, Touch ID or the passcode first.
    ///
    /// A cancelled prompt leaves the toggle as it was.
    @MainActor
    public func setAppLockEnabled(_ isEnabled: Bool) async {
        let reason = isEnabled ? Strings.Settings.appLockTurnOnReason : Strings.Settings.appLockTurnOffReason
        _ = await appLockSettings.setEnabled(isEnabled, reason: reason)
        copyAppLockState()
    }

    @MainActor
    public func selectAppLockDelay(_ delay: AppLockDelay) {
        appLockSettings.setDelay(delay)
        copyAppLockState()
    }

    /// Re-reads the link to the shared file.
    public func refreshCloudSharingStatus() {
        cloudSharingStatus = Self.resolveCloudSharingStatus(from: userDefaultsStorage)
    }

    @MainActor
    public func configureSharing(folderURL: URL, fileName: String) async {
        do {
            try await configureCloudSharingUseCase.execute(folderURL: folderURL, fileName: fileName)
            refreshCloudSharingStatus()
        } catch {
            Logger.shared.error("Failed to configure sharing: \(error.localizedDescription)")
        }
    }

    @MainActor
    public func disableSharing() async {
        do {
            try await disableCloudSharingUseCase.execute()
            refreshCloudSharingStatus()
        } catch {
            Logger.shared.error("Failed to disable sharing: \(error.localizedDescription)")
        }
    }

    // MARK: - Developer

    /// Developer › Preview Tips: "Split a receipt" shows the next time Add Transaction opens, "Hold + to
    /// speak" after the next new transaction (ADR 0062).
    @MainActor
    public func previewTipsOnNextTrigger() {
        guard let featureTipPreviewing else {
            Logger.shared.error("[SettingsViewModel] Preview Tips tapped without a tip previewer")
            return
        }
        featureTipPreviewing.previewOnNextTrigger()
        isTipPreviewRequested = true
    }

    // MARK: - Default Data

    /// Adds the default categories and accounts.
    @MainActor
    @discardableResult
    public func addDefaultData() async -> SettingsActionResult {
        guard !isAddingDefaultData else { return .skipped }
        isAddingDefaultData = true
        defer { isAddingDefaultData = false }
        do {
            try await seedDefaultDataUseCase.execute()
            return .succeeded
        } catch {
            Logger.shared.error("Seed default data failed: \(error)")
            return .failed
        }
    }

    // MARK: - Erase Data

    @MainActor
    public func eraseAllData() async {
        guard !isErasingData else { return }
        isErasingData = true
        defer { isErasingData = false }
        do {
            try await eraseDataUseCase.execute()
            refreshCloudSharingStatus()
        } catch {
            Logger.shared.error("Erase data failed: \(error.localizedDescription)")
        }
    }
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

private extension SettingsViewModel {
    @MainActor
    func copyAppLockState() {
        appLock = appLockSettings.settings
    }

    static func resolveCloudSharingStatus(from userDefaultsStorage: UserDefaultsStorageProtocol) -> CloudSharingStatus {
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
    }
}
