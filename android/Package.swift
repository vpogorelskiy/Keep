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
        .package(path: "../shared/Packages/Core/Analytics"),
        .package(path: "../shared/Packages/Core/Assets"),
        .package(path: "../shared/Packages/Core/CoreDomain"),
        .package(path: "../shared/Packages/Core/CoreUI"),
        .package(path: "../shared/Packages/Core/CoreUtilities"),
        .package(path: "../shared/Packages/Core/Icons"),
        .package(path: "../shared/Packages/Features/AboutApi"),
        .package(path: "../shared/Packages/Features/Accounts"),
        .package(path: "../shared/Packages/Features/AccountsApi"),
        .package(path: "../shared/Packages/Features/Budgets"),
        .package(path: "../shared/Packages/Features/BudgetsApi"),
        .package(path: "../shared/Packages/Features/Categories"),
        .package(path: "../shared/Packages/Features/CategoriesApi"),
        .package(path: "../shared/Packages/Features/CurrenciesApi"),
        .package(path: "../shared/Packages/Features/ExportApi"),
        .package(path: "../shared/Packages/Features/Favorites"),
        .package(path: "../shared/Packages/Features/FavoritesApi"),
        .package(path: "../shared/Packages/Features/HelpApi"),
        .package(path: "../shared/Packages/Features/IconPickerApi"),
        .package(path: "../shared/Packages/Features/IntroGuideApi"),
        .package(path: "../shared/Packages/Features/Overview"),
        .package(path: "../shared/Packages/Features/OverviewApi"),
        .package(path: "../shared/Packages/Features/RecurringApi"),
        .package(path: "../shared/Packages/Features/SettingsApi"),
        .package(path: "../shared/Packages/Features/SharedAccess"),
        .package(path: "../shared/Packages/Features/SharedAccessApi"),
        .package(path: "../shared/Packages/Features/Tags"),
        .package(path: "../shared/Packages/Features/TagsApi"),
        .package(path: "../shared/Packages/Features/Transactions"),
        .package(path: "../shared/Packages/Features/TransactionsApi"),
        .package(path: "../shared/Packages/Features/VoiceInputApi"),
        .package(path: "../shared/Packages/Features/WalletPaymentsApi"),
        .package(path: "../shared/Packages/Services/AppLockApi"),
        .package(path: "../shared/Packages/Services/AppReview"),
        .package(path: "../shared/Packages/Services/AutomergeStore"),
        .package(path: "../shared/Packages/Services/AutomergeStoreApi"),
        .package(path: "../shared/Packages/Services/SQLiteStore"),
        .package(path: "../shared/Packages/Services/StorageApi"),
        .package(path: "../shared/Packages/Support/TestSupport")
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
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "RecurringApi", package: "RecurringApi"),
                .product(name: "SettingsApi", package: "SettingsApi"),
                .product(name: "SharedAccess", package: "SharedAccess"),
                .product(name: "SharedAccessApi", package: "SharedAccessApi"),
                .product(name: "Categories", package: "Categories"),
                .product(name: "HelpApi", package: "HelpApi"),
                .product(name: "Tags", package: "Tags"),
                .product(name: "TagsApi", package: "TagsApi"),
                .product(name: "WalletPaymentsApi", package: "WalletPaymentsApi"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "StorageApi", package: "StorageApi"),
                .product(name: "AutomergeStore", package: "AutomergeStore"),
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                "DocumentFileStorage",
                "LocalFileStorage",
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
                .product(name: "AboutApi", package: "AboutApi"),
                .product(name: "Accounts", package: "Accounts"),
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "Budgets", package: "Budgets"),
                .product(name: "BudgetsApi", package: "BudgetsApi"),
                .product(name: "Categories", package: "Categories"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "ExportApi", package: "ExportApi"),
                .product(name: "Favorites", package: "Favorites"),
                .product(name: "FavoritesApi", package: "FavoritesApi"),
                .product(name: "HelpApi", package: "HelpApi"),
                .product(name: "IconPickerApi", package: "IconPickerApi"),
                .product(name: "IntroGuideApi", package: "IntroGuideApi"),
                .product(name: "Overview", package: "Overview"),
                .product(name: "OverviewApi", package: "OverviewApi"),
                .product(name: "RecurringApi", package: "RecurringApi"),
                .product(name: "SettingsApi", package: "SettingsApi"),
                .product(name: "SharedAccess", package: "SharedAccess"),
                .product(name: "SharedAccessApi", package: "SharedAccessApi"),
                .product(name: "Tags", package: "Tags"),
                .product(name: "TagsApi", package: "TagsApi"),
                .product(name: "Transactions", package: "Transactions"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "VoiceInputApi", package: "VoiceInputApi"),
                .product(name: "WalletPaymentsApi", package: "WalletPaymentsApi"),
                .product(name: "AppLockApi", package: "AppLockApi"),
                .product(name: "AppReview", package: "AppReview"),
                .product(name: "AutomergeStore", package: "AutomergeStore"),
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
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
                .product(name: "AutomergeStore", package: "AutomergeStore"),
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                .product(name: "CoreDomain", package: "CoreDomain"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "StorageApi", package: "StorageApi"),
                .product(name: "TestSupport", package: "TestSupport"),
                .product(name: "Automerge", package: "automerge-swift")
            ]
        )
    ],
    // Like every shared package: the domain entities aren't Sendable yet.
    swiftLanguageModes: [.v5]
)
