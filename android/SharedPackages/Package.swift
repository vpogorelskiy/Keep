// swift-tools-version: 6.1
// Builds every shared package that has an Android part, in one graph: android/scripts/build-packages.sh, locally and in
// CI. No product uses it. A package that gets the KEEP_ANDROID block is added here, except TestSupport: only test targets
// use it, and its block only drops a linker flag. Building the packages one by one fails with "no such module 'SwiftUI'"
// for some of them (Icons, CategoriesApi), so the umbrella is what proves they build.
import PackageDescription

let package = Package(
    name: "SharedPackages",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SharedPackages", targets: ["SharedPackages"])
    ],
    dependencies: [
        .package(path: "../../ios/Packages/Core/Analytics"),
        .package(path: "../../ios/Packages/Core/Assets"),
        .package(path: "../../ios/Packages/Core/CoreDomain"),
        .package(path: "../../ios/Packages/Core/CoreUI"),
        .package(path: "../../ios/Packages/Core/CoreUtilities"),
        .package(path: "../../ios/Packages/Core/Icons"),
        .package(path: "../../ios/Packages/Features/AboutApi"),
        .package(path: "../../ios/Packages/Features/Accounts"),
        .package(path: "../../ios/Packages/Features/AccountsApi"),
        .package(path: "../../ios/Packages/Features/Budgets"),
        .package(path: "../../ios/Packages/Features/BudgetsApi"),
        .package(path: "../../ios/Packages/Features/Categories"),
        .package(path: "../../ios/Packages/Features/CategoriesApi"),
        .package(path: "../../ios/Packages/Features/CurrenciesApi"),
        .package(path: "../../ios/Packages/Features/ExportApi"),
        .package(path: "../../ios/Packages/Features/Favorites"),
        .package(path: "../../ios/Packages/Features/FavoritesApi"),
        .package(path: "../../ios/Packages/Features/HelpApi"),
        .package(path: "../../ios/Packages/Features/IconPickerApi"),
        .package(path: "../../ios/Packages/Features/IntroGuideApi"),
        .package(path: "../../ios/Packages/Features/Overview"),
        .package(path: "../../ios/Packages/Features/OverviewApi"),
        .package(path: "../../ios/Packages/Features/RecurringApi"),
        .package(path: "../../ios/Packages/Features/SettingsApi"),
        .package(path: "../../ios/Packages/Features/SharedAccessApi"),
        .package(path: "../../ios/Packages/Features/Tags"),
        .package(path: "../../ios/Packages/Features/TagsApi"),
        .package(path: "../../ios/Packages/Features/Transactions"),
        .package(path: "../../ios/Packages/Features/TransactionsApi"),
        .package(path: "../../ios/Packages/Features/VoiceInputApi"),
        .package(path: "../../ios/Packages/Features/WalletPaymentsApi"),
        .package(path: "../../ios/Packages/Services/AppLock"),
        .package(path: "../../ios/Packages/Services/AppReview"),
        .package(path: "../../ios/Packages/Services/AutomergeStore"),
        .package(path: "../../ios/Packages/Services/AutomergeStoreApi"),
        .package(path: "../../ios/Packages/Services/LocalFileStorage"),
        .package(path: "../../ios/Packages/Services/SQLiteStore"),
        .package(path: "../../ios/Packages/Services/StorageApi")
    ],
    targets: [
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
                .product(name: "SharedAccessApi", package: "SharedAccessApi"),
                .product(name: "Tags", package: "Tags"),
                .product(name: "TagsApi", package: "TagsApi"),
                .product(name: "Transactions", package: "Transactions"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "VoiceInputApi", package: "VoiceInputApi"),
                .product(name: "WalletPaymentsApi", package: "WalletPaymentsApi"),
                .product(name: "AppLockApi", package: "AppLock"),
                .product(name: "AppReview", package: "AppReview"),
                .product(name: "AutomergeStore", package: "AutomergeStore"),
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                .product(name: "LocalFileStorage", package: "LocalFileStorage"),
                .product(name: "SQLiteStore", package: "SQLiteStore"),
                .product(name: "StorageApi", package: "StorageApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
