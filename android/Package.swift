// swift-tools-version: 6.1
// Everything Android ships that iOS doesn't (ADR 0087), built with Skip Fuse (ADR 0076): the app, its storage modules and
// the umbrella over the shared packages. Build it with the scripts in scripts/: they set KEEP_ANDROID, without which the
// shared packages below declare nothing for Android.
import PackageDescription

let package = Package(
    name: "android",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "Keep", type: .dynamic, targets: ["Keep"]),
        .library(name: "SharedPackages", targets: ["SharedPackages"])
    ],
    dependencies: [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0"),
        .package(url: "https://github.com/hmlongco/Factory.git", from: "3.7.1"),
        // The same copy as AutomergeStore's; env.sh sets the path (ADR 0077).
        .package(path: Context.environment["KEEP_AUTOMERGE_PATH"] ?? "automerge/automerge-swift"),
        .package(path: "../shared/Core/Analytics"),
        .package(path: "../shared/Core/Assets"),
        .package(path: "../shared/Core/CoreDomain"),
        .package(path: "../shared/Core/CoreUI"),
        .package(path: "../shared/Core/CoreUtilities"),
        .package(path: "../shared/Core/Icons"),
        .package(path: "../shared/Features/About"),
        .package(path: "../shared/Features/AboutApi"),
        .package(path: "../shared/Services/ActionAnalytics"),
        .package(path: "../shared/Features/Accounts"),
        .package(path: "../shared/Features/AccountsApi"),
        .package(path: "../shared/Features/Budgets"),
        .package(path: "../shared/Features/BudgetsApi"),
        .package(path: "../shared/Features/Categories"),
        .package(path: "../shared/Features/CategoriesApi"),
        .package(path: "../shared/Features/Currencies"),
        .package(path: "../shared/Features/CurrenciesApi"),
        .package(path: "../shared/Features/Export"),
        .package(path: "../shared/Features/ExportApi"),
        .package(path: "../shared/Features/Favorites"),
        .package(path: "../shared/Features/FavoritesApi"),
        .package(path: "../shared/Features/HelpApi"),
        .package(path: "../shared/Features/IconPicker"),
        .package(path: "../shared/Features/IconPickerApi"),
        .package(path: "../shared/Features/IntroGuide"),
        .package(path: "../shared/Features/IntroGuideApi"),
        .package(path: "../shared/Features/Overview"),
        .package(path: "../shared/Features/OverviewApi"),
        .package(path: "../shared/Features/Recurring"),
        .package(path: "../shared/Features/RecurringApi"),
        .package(path: "../shared/Features/Settings"),
        .package(path: "../shared/Features/SettingsApi"),
        .package(path: "../shared/Features/SharedAccess"),
        .package(path: "../shared/Features/SharedAccessApi"),
        .package(path: "../shared/Features/Tags"),
        .package(path: "../shared/Features/TagsApi"),
        .package(path: "../shared/Features/Transactions"),
        .package(path: "../shared/Features/TransactionsApi"),
        .package(path: "../shared/Features/VoiceInput"),
        .package(path: "../shared/Features/VoiceInputApi"),
        .package(path: "../shared/Features/WalletPaymentsApi"),
        .package(path: "../shared/Services/AppLock"),
        .package(path: "../shared/Services/AppLockApi"),
        .package(path: "../shared/Services/AppReview"),
        .package(path: "../shared/Services/AutomergeStore"),
        .package(path: "../shared/Services/AutomergeStoreApi"),
        .package(path: "../shared/Services/MonetizationApi"),
        .package(path: "../shared/Services/SQLiteStore"),
        .package(path: "../shared/Services/StorageApi"),
        .package(path: "../shared/Support/TestSupport")
    ],
    targets: [
        .target(
            name: "Keep",
            dependencies: [
                .product(name: "SkipFuseUI", package: "skip-fuse-ui"),
                .product(name: "Analytics", package: "Analytics"),
                .product(name: "CoreDomain", package: "CoreDomain"),
                .product(name: "FactoryKit", package: "Factory"),
                .product(name: "Transactions", package: "Transactions"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "Accounts", package: "Accounts"),
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "Budgets", package: "Budgets"),
                .product(name: "BudgetsApi", package: "BudgetsApi"),
                .product(name: "Favorites", package: "Favorites"),
                .product(name: "FavoritesApi", package: "FavoritesApi"),
                .product(name: "Overview", package: "Overview"),
                .product(name: "OverviewApi", package: "OverviewApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "Currencies", package: "Currencies"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "Recurring", package: "Recurring"),
                .product(name: "RecurringApi", package: "RecurringApi"),
                .product(name: "Settings", package: "Settings"),
                .product(name: "SettingsApi", package: "SettingsApi"),
                .product(name: "SharedAccess", package: "SharedAccess"),
                .product(name: "SharedAccessApi", package: "SharedAccessApi"),
                .product(name: "Categories", package: "Categories"),
                .product(name: "HelpApi", package: "HelpApi"),
                .product(name: "About", package: "About"),
                .product(name: "AboutApi", package: "AboutApi"),
                .product(name: "ActionAnalytics", package: "ActionAnalytics"),
                .product(name: "AppLock", package: "AppLock"),
                .product(name: "AppLockApi", package: "AppLockApi"),
                .product(name: "Export", package: "Export"),
                .product(name: "ExportApi", package: "ExportApi"),
                .product(name: "IconPicker", package: "IconPicker"),
                .product(name: "IconPickerApi", package: "IconPickerApi"),
                .product(name: "Icons", package: "Icons"),
                .product(name: "IntroGuide", package: "IntroGuide"),
                .product(name: "IntroGuideApi", package: "IntroGuideApi"),
                .product(name: "Tags", package: "Tags"),
                .product(name: "TagsApi", package: "TagsApi"),
                .product(name: "WalletPaymentsApi", package: "WalletPaymentsApi"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "StorageApi", package: "StorageApi"),
                .product(name: "AutomergeStore", package: "AutomergeStore"),
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                .product(name: "VoiceInput", package: "VoiceInput"),
                .product(name: "VoiceInputApi", package: "VoiceInputApi"),
                "DocumentFileStorage",
                "LocalFileStorage",
                "ReminderAlarms",
                "SpeechInput",
                "UsageReporting",
                .product(name: "SQLiteStore", package: "SQLiteStore"),
                .product(name: "Assets", package: "Assets"),
                .product(name: "CoreUI", package: "CoreUI")
            ],
            resources: [.process("Resources")],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        ),
        // The space file on the device (ADR 0084) and in another app's storage (ADR 0086).
        .target(
            name: "LocalFileStorage",
            dependencies: [
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                .product(name: "StorageApi", package: "StorageApi"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "SkipFuse", package: "skip-fuse")
            ],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        ),
        .target(
            name: "DocumentFileStorage",
            dependencies: [
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                .product(name: "StorageApi", package: "StorageApi"),
                .product(name: "CoreDomain", package: "CoreDomain"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "SkipFuse", package: "skip-fuse")
            ],
            exclude: ["README.md"],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        ),
        // Voice input's recognizer over Android's speech recognition (ADR 0089).
        .target(
            name: "SpeechInput",
            dependencies: [
                .product(name: "VoiceInputApi", package: "VoiceInputApi"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "SkipFuse", package: "skip-fuse")
            ],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        ),
        // The pending recurring reminders over Android's alarms (ADR 0091).
        .target(
            name: "ReminderAlarms",
            dependencies: [
                .product(name: "RecurringApi", package: "RecurringApi"),
                .product(name: "CoreDomain", package: "CoreDomain"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "SkipFuse", package: "skip-fuse")
            ],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        ),
        // Usage statistics and crash reports, only with the user's consent (ADR 0093).
        .target(
            name: "UsageReporting",
            dependencies: [
                .product(name: "Analytics", package: "Analytics"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "SkipFuse", package: "skip-fuse")
            ],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        ),
        // Every shared package with an Android part, in one graph: scripts/build-packages.sh, locally and in CI (ADR 0083).
        // No code of its own, and the app doesn't use it. A new package in shared/ is added here (`fastlane lint` checks).
        // Building the packages one by one fails with "no such module 'SwiftUI'" for some of them (Icons, CategoriesApi).
        .target(
            name: "SharedPackages",
            dependencies: [
                .product(name: "Analytics", package: "Analytics"),
                .product(name: "Assets", package: "Assets"),
                .product(name: "CoreDomain", package: "CoreDomain"),
                .product(name: "CoreUI", package: "CoreUI"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "Icons", package: "Icons"),
                .product(name: "About", package: "About"),
                .product(name: "AboutApi", package: "AboutApi"),
                .product(name: "ActionAnalytics", package: "ActionAnalytics"),
                .product(name: "Accounts", package: "Accounts"),
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "Budgets", package: "Budgets"),
                .product(name: "BudgetsApi", package: "BudgetsApi"),
                .product(name: "Categories", package: "Categories"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "Currencies", package: "Currencies"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "Export", package: "Export"),
                .product(name: "ExportApi", package: "ExportApi"),
                .product(name: "Favorites", package: "Favorites"),
                .product(name: "FavoritesApi", package: "FavoritesApi"),
                .product(name: "HelpApi", package: "HelpApi"),
                .product(name: "IconPicker", package: "IconPicker"),
                .product(name: "IconPickerApi", package: "IconPickerApi"),
                .product(name: "IntroGuide", package: "IntroGuide"),
                .product(name: "IntroGuideApi", package: "IntroGuideApi"),
                .product(name: "Overview", package: "Overview"),
                .product(name: "OverviewApi", package: "OverviewApi"),
                .product(name: "Recurring", package: "Recurring"),
                .product(name: "RecurringApi", package: "RecurringApi"),
                .product(name: "Settings", package: "Settings"),
                .product(name: "SettingsApi", package: "SettingsApi"),
                .product(name: "SharedAccess", package: "SharedAccess"),
                .product(name: "SharedAccessApi", package: "SharedAccessApi"),
                .product(name: "Tags", package: "Tags"),
                .product(name: "TagsApi", package: "TagsApi"),
                .product(name: "Transactions", package: "Transactions"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "VoiceInput", package: "VoiceInput"),
                .product(name: "VoiceInputApi", package: "VoiceInputApi"),
                .product(name: "WalletPaymentsApi", package: "WalletPaymentsApi"),
                .product(name: "AppLock", package: "AppLock"),
                .product(name: "AppLockApi", package: "AppLockApi"),
                .product(name: "AppReview", package: "AppReview"),
                .product(name: "AutomergeStore", package: "AutomergeStore"),
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                .product(name: "MonetizationApi", package: "MonetizationApi"),
                .product(name: "SQLiteStore", package: "SQLiteStore"),
                .product(name: "StorageApi", package: "StorageApi")
            ]
        ),
        // One test target, with a folder per module: `skip android test` runs only one of several and still passes. The
        // storage modules' folders may not import Automerge (ADR 0073); SharedDocumentStore covers the store over them.
        .testTarget(
            name: "AndroidTests",
            dependencies: [
                "DocumentFileStorage",
                "LocalFileStorage",
                "ReminderAlarms",
                "SpeechInput",
                "UsageReporting",
                .product(name: "Analytics", package: "Analytics"),
                .product(name: "AutomergeStore", package: "AutomergeStore"),
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                .product(name: "CoreDomain", package: "CoreDomain"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "RecurringApi", package: "RecurringApi"),
                .product(name: "StorageApi", package: "StorageApi"),
                .product(name: "TestSupport", package: "TestSupport"),
                .product(name: "VoiceInputApi", package: "VoiceInputApi"),
                .product(name: "Automerge", package: "automerge-swift")
            ]
        )
    ],
    // Like every shared package: the domain entities aren't Sendable yet.
    swiftLanguageModes: [.v5]
)
