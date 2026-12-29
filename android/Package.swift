// swift-tools-version: 6.1
// The Android app, built with Skip Fuse (ADR 0076). Build it with the scripts in scripts/: they set
// KEEP_ANDROID, without which the shared packages below declare nothing for Android.
import PackageDescription

let package = Package(
    name: "android",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "Keep", type: .dynamic, targets: ["Keep"])
    ],
    dependencies: [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0"),
        .package(url: "https://github.com/hmlongco/Factory.git", from: "3.7.1"),
        .package(path: "../ios/Packages/Core/Analytics"),
        .package(path: "../ios/Packages/Core/CoreDomain"),
        .package(path: "../ios/Packages/Features/Transactions"),
        .package(path: "../ios/Packages/Features/TransactionsApi"),
        .package(path: "../ios/Packages/Features/Accounts"),
        .package(path: "../ios/Packages/Features/AccountsApi"),
        .package(path: "../ios/Packages/Features/Budgets"),
        .package(path: "../ios/Packages/Features/BudgetsApi"),
        .package(path: "../ios/Packages/Features/Favorites"),
        .package(path: "../ios/Packages/Features/FavoritesApi"),
        .package(path: "../ios/Packages/Features/Overview"),
        .package(path: "../ios/Packages/Features/OverviewApi"),
        .package(path: "../ios/Packages/Features/CategoriesApi"),
        .package(path: "../ios/Packages/Features/CurrenciesApi"),
        .package(path: "../ios/Packages/Features/RecurringApi"),
        .package(path: "../ios/Packages/Features/SettingsApi"),
        .package(path: "../ios/Packages/Features/SharedAccess"),
        .package(path: "../ios/Packages/Features/SharedAccessApi"),
        .package(path: "../ios/Packages/Features/Categories"),
        .package(path: "../ios/Packages/Features/HelpApi"),
        .package(path: "../ios/Packages/Features/Tags"),
        .package(path: "../ios/Packages/Features/TagsApi"),
        .package(path: "../ios/Packages/Features/WalletPaymentsApi"),
        .package(path: "../ios/Packages/Core/CoreUtilities"),
        .package(path: "../ios/Packages/Services/StorageApi"),
        .package(path: "../ios/Packages/Services/AutomergeStore"),
        .package(path: "../ios/Packages/Services/AutomergeStoreApi"),
        .package(path: "../ios/Packages/Services/DocumentFileStorage"),
        .package(path: "../ios/Packages/Services/LocalFileStorage"),
        .package(path: "../ios/Packages/Services/SQLiteStore"),
        .package(path: "../ios/Packages/Core/Assets"),
        .package(path: "../ios/Packages/Core/CoreUI")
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
                .product(name: "DocumentFileStorage", package: "DocumentFileStorage"),
                .product(name: "LocalFileStorage", package: "LocalFileStorage"),
                .product(name: "SQLiteStore", package: "SQLiteStore"),
                .product(name: "Assets", package: "Assets"),
                .product(name: "CoreUI", package: "CoreUI")
            ],
            resources: [.process("Resources")],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        )
    ],
    // Like every shared package: the domain entities aren't Sendable yet.
    swiftLanguageModes: [.v5]
)
