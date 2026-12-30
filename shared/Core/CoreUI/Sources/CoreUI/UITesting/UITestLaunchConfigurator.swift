#if canImport(UIKit)
import Foundation
import os
import UIKit

/// Prepares the app for a UI test run from its launch arguments, before the first frame.
public enum UITestLaunchConfigurator {
  /// `LocalStore.fileName` (SQLiteStore, which CoreUI can't import), in Application Support.
  private static let localStoreFileName = "local-store.sqlite"
  private static let localStoreFileSuffixes = ["", "-wal", "-shm"]
  private static let automergeDocumentFileName = "keep.keep"
  /// `UserDefaultsKey.analyticsConsent` (CoreUtilities) and its `AnalyticsConsent` raw values (Analytics).
  private static let analyticsConsentKey = "analytics.consent"
  private static let analyticsConsentValues = ["shared": "shared", "not-shared": "not_shared"]
  private static let supportCardTransactions = 30
  private static let supportCardCountingDays: TimeInterval = 15
  private static let secondsPerDay: TimeInterval = 86_400
  /// The key `AutomergeICloudConfiguration` (StorageApi, which CoreUI can't import) reads too.
  private static let iCloudContainerKey = "KeepICloudContainer"

  /// The fixture named after `--ui-fixture` on the command line, or `nil` when there is none.
  public static var fixtureName: String? {
    fixtureName(in: CommandLine.arguments)
  }

  /// The state named after `--ui-recovery-case` on the command line, or `nil` when there is none.
  public static var recoveryCaseName: String? {
    guard let index = CommandLine.arguments.firstIndex(of: AppLaunchArguments.recoveryCase),
          CommandLine.arguments.indices.contains(index + 1) else {
      return nil
    }
    return CommandLine.arguments[index + 1]
  }

  /// The case named after `--ui-shared-access-case` on the command line, or `nil` when there is none.
  public static var sharedAccessCaseName: String? {
    guard let index = CommandLine.arguments.firstIndex(of: AppLaunchArguments.sharedAccessCase),
          CommandLine.arguments.indices.contains(index + 1) else {
      return nil
    }
    return CommandLine.arguments[index + 1]
  }

  /// The value after `--ui-app-lock` (`available`, `unavailable`, `locked`), or `nil` when it isn't set.
  public static var appLockMode: String? {
    guard let index = CommandLine.arguments.firstIndex(of: AppLaunchArguments.appLock),
          CommandLine.arguments.indices.contains(index + 1) else {
      return nil
    }
    return CommandLine.arguments[index + 1]
  }

  /// The value after `--ui-apple-pay` (`connected`), or `nil` when it isn't set.
  public static var applePayCase: String? {
    guard let index = CommandLine.arguments.firstIndex(of: AppLaunchArguments.applePay),
          CommandLine.arguments.indices.contains(index + 1) else {
      return nil
    }
    return CommandLine.arguments[index + 1]
  }

  /// The value after `--ui-analytics-consent` (`shared`, `not-shared`), or `nil` when it isn't set.
  public static var analyticsConsent: String? {
    guard let index = CommandLine.arguments.firstIndex(of: AppLaunchArguments.analyticsConsent),
          CommandLine.arguments.indices.contains(index + 1) else {
      return nil
    }
    return CommandLine.arguments[index + 1]
  }

  /// Whether the app was launched by a UI test (`--uitesting`).
  public static var isUITesting: Bool {
    CommandLine.arguments.contains(AppLaunchArguments.uiTesting)
  }

  /// Whether the launch starts from empty storage (`--reset-storage`).
  public static var resetsStorage: Bool {
    CommandLine.arguments.contains(AppLaunchArguments.resetStorage)
  }

  /// The value after `--ui-show-tips` (`all` or comma-separated tip ids), or `nil` when it isn't set.
  public static var showTipsValue: String? {
    guard let index = CommandLine.arguments.firstIndex(of: AppLaunchArguments.showTips),
          CommandLine.arguments.indices.contains(index + 1) else {
      return nil
    }
    return CommandLine.arguments[index + 1]
  }

  /// File the app mirrors its log to in UI-test launches (`AppLaunchArguments.appLogFileEnvironmentKey`),
  /// or `nil` when it isn't set.
  public static var appLogFilePath: String? {
    let path = ProcessInfo.processInfo.environment[AppLaunchArguments.appLogFileEnvironmentKey] ?? ""
    return path.isEmpty ? nil : path
  }

  /// A temporary file holding the CSV a UI test supplied, or `nil` outside UI-test launches.
  public static var importCSVFileURL: URL? {
    guard CommandLine.arguments.contains(AppLaunchArguments.uiTesting),
          let csv = ProcessInfo.processInfo.environment[AppLaunchArguments.importCSVEnvironmentKey],
          !csv.isEmpty else {
      return nil
    }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("transactions-2025.csv")
    try? csv.write(to: url, atomically: true, encoding: .utf8)
    return url
  }

  static func fixtureName(in arguments: [String]) -> String? {
    guard let index = arguments.firstIndex(of: AppLaunchArguments.uiFixture),
          arguments.indices.contains(index + 1) else {
      return nil
    }
    let name = arguments[index + 1].trimmingCharacters(in: .whitespaces)
    return name.isEmpty || name.hasPrefix("-") ? nil : name
  }

  public static func applyIfNeeded() {
    let arguments = CommandLine.arguments

    if arguments.contains(AppLaunchArguments.resetStorage) {
      resetPersistentStores()
      // The in-app language override picked in Settings is stored in UserDefaults.standard and would
      // otherwise outlive resetStorage's document wipe.
      UserDefaults.standard.removeObject(forKey: "AppleLanguages")
      // Clear persisted selection prefs so forms don't auto-prefill a stale last-used
      // account/category across launches (the store itself is wiped above), and reset the
      // date format so date assertions start from the system format and the Favorites
      // layout so every test starts on the grid.
      for key in [
        // The document is gone, so its link and the heads the local store reflected no longer apply.
        "iCloudSharingBookmark",
        "documentReflectedHeads",
        "dev.recovery.usesTestFile",
        "dev.recovery.previousLink",
        "dev.recovery.testFileBroken",
        "dev.recovery.slowNextOpen",
        "lastUsedAccountId",
        "lastUsedCategoryId",
        "lastUsedProjectId",
        "categoryOrder",
        "collapsedCategoryIds",
        "defaultAccountId",
        // `UserDefaultsKey.accountsGrouping` (CoreUtilities): every test starts grouped by category.
        "accountsGrouping",
        "appDateFormat",
        "firstWeekday",
        // The App Store review prompt counts transactions across launches; left alone it pops up
        // over later tests once a run has added a handful of transactions.
        "appReviewTransactionsCreated",
        // A mock donation would otherwise hide the support card in later tests, and a card shown once
        // never comes back (`UserDefaultsKey.supportCardShown`, `.supportCardCountingSince`).
        "hasDonated",
        "supportCard.shown",
        "supportCard.countingSince",
        "appReviewLastRequestedAtCount",
        // A theme picked earlier would force light or dark and override the device appearance
        // that screenshot tests switch.
        "appColorScheme",
        // `UserDefaultsKey.favoritesLayout` (CoreUtilities): every test starts on the grid.
        "favorites.layout",
        "overview.chartMode",
        // `UserDefaultsKey.selectedTab` (CoreUtilities): every test starts on Home, not the tab the
        // previous test left open.
        "app.selectedTab",
        // Currency setup runs again from the device locale: default currency and first-launch
        // pins, so a pin or Make Default in one test doesn't leak into the next.
        "defaultCurrencyId",
        "pinnedCurrencyIds",
        "currencyPinsSeeded",
        "seenAccountCurrencies",
        "customExchangeRates",
        // `AppLockPreferenceKey` (AppLock): every test starts with App lock off.
        "appLock.enabled",
        "appLock.delay",
        // `UserDefaultsKey.walletPaymentCards` / `.applePaySetup`: every test starts with
        // Apple Pay not set up and no cards.
        "walletPayments.cards",
        "walletPayments.setup",
        // Every test starts with the usage statistics question unanswered, unless it passes
        // `--ui-analytics-consent` (applied below).
        analyticsConsentKey
      ] {
        UserDefaults.standard.removeObject(forKey: key)
      }
      // Suppress first-launch default-data seeding on the wiped store. Without this,
      // a fresh simulator would re-seed the default accounts/categories, breaking tests
      // that assume an empty start (e.g. "save disabled with no account").
      UserDefaults.standard.set(true, forKey: "initialSetupCompleted")
    }

    if arguments.contains(AppLaunchArguments.supportCard) {
      seedSupportCard()
    }

    if appLockMode == "locked" {
      UserDefaults.standard.set(true, forKey: "appLock.enabled")
    }

    if let consent = analyticsConsent {
      if let stored = analyticsConsentValues[consent] {
        UserDefaults.standard.set(stored, forKey: analyticsConsentKey)
      } else {
        preconditionFailure("Unknown --ui-analytics-consent value: \(consent)")
      }
    }

    if arguments.contains(AppLaunchArguments.uiTesting) {
      UIView.setAnimationsEnabled(false)
    }
  }

  /// The bundle's `KeepICloudContainer`, or nil when it has no usable one.
  static func iCloudContainerIdentifier(in bundle: Bundle) -> String? {
    guard let identifier = bundle.object(forInfoDictionaryKey: iCloudContainerKey) as? String,
          !identifier.isEmpty, !identifier.contains("$(") else {
      return nil
    }
    return identifier
  }

  private static func resetPersistentStores() {
    let fileManager = FileManager.default
    guard let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first else {
      return
    }

    let applicationSupportURL = URL.applicationSupportDirectory
    let localPaths = [documentsURL.appendingPathComponent(automergeDocumentFileName)]
      + localStoreFileSuffixes.map { applicationSupportURL.appendingPathComponent(localStoreFileName + $0) }

    for url in localPaths where fileManager.fileExists(atPath: url.path) {
      try? fileManager.removeItem(at: url)
    }

    guard let container = iCloudContainerIdentifier(in: .main) else {
      os.Logger(subsystem: Bundle.main.bundleIdentifier ?? "", category: "General")
        .error("UI-test reset: no iCloud container in Info.plist, so the iCloud copy stays")
      return
    }
    if let ubiquityDocuments = fileManager.url(forUbiquityContainerIdentifier: container)?
      .appendingPathComponent("Documents") {
      let ubiquityAutomerge = ubiquityDocuments.appendingPathComponent(automergeDocumentFileName)
      if fileManager.fileExists(atPath: ubiquityAutomerge.path) {
        try? fileManager.removeItem(at: ubiquityAutomerge)
      }
    }
  }
}

// MARK: - Private Methods

private extension UITestLaunchConfigurator {
  /// The facts `SupportPromptPolicy` (Monetization) needs to show the card. The review prompt is marked as
  /// asked at the same count, so a transaction added in the test doesn't trigger it.
  static func seedSupportCard() {
    let defaults = UserDefaults.standard
    defaults.set(supportCardTransactions, forKey: "appReviewTransactionsCreated")
    defaults.set(supportCardTransactions, forKey: "appReviewLastRequestedAtCount")
    defaults.set(
      Date().addingTimeInterval(-supportCardCountingDays * secondsPerDay),
      forKey: "supportCard.countingSince"
    )
    defaults.removeObject(forKey: "supportCard.shown")
    defaults.removeObject(forKey: "hasDonated")
  }
}
#endif
