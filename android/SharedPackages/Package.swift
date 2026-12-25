// swift-tools-version: 6.1
// Builds every shared package that has an Android part, in one graph: android/scripts/build-packages.sh, locally and in
// CI. No product uses it. A package that gets the KEEP_ANDROID block is added here. Building the packages one by one
// fails with "no such module 'SwiftUI'" for some of them (Icons, CategoriesApi), so the umbrella is what proves they build.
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
        .package(path: "../../ios/Packages/Core/CombineCompat"),
        .package(path: "../../ios/Packages/Core/CoreDomain"),
        .package(path: "../../ios/Packages/Core/CoreUI"),
        .package(path: "../../ios/Packages/Core/CoreUtilities"),
        .package(path: "../../ios/Packages/Core/Icons"),
        .package(path: "../../ios/Packages/Features/AccountsApi"),
        .package(path: "../../ios/Packages/Features/CategoriesApi"),
        .package(path: "../../ios/Packages/Features/CurrenciesApi"),
        .package(path: "../../ios/Packages/Features/IconPickerApi"),
        .package(path: "../../ios/Packages/Features/RecurringApi"),
        .package(path: "../../ios/Packages/Features/Transactions"),
        .package(path: "../../ios/Packages/Features/TransactionsApi"),
        .package(path: "../../ios/Packages/Services/AutomergeStore"),
        .package(path: "../../ios/Packages/Services/SQLiteStore"),
        .package(path: "../../ios/Packages/Services/StorageApi")
    ],
    targets: [
        .target(
            name: "SharedPackages",
            dependencies: [
                .product(name: "Analytics", package: "Analytics"),
                .product(name: "Assets", package: "Assets"),
                .product(name: "CombineCompat", package: "CombineCompat"),
                .product(name: "CoreDomain", package: "CoreDomain"),
                .product(name: "CoreUI", package: "CoreUI"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "Icons", package: "Icons"),
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "IconPickerApi", package: "IconPickerApi"),
                .product(name: "RecurringApi", package: "RecurringApi"),
                .product(name: "Transactions", package: "Transactions"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "AutomergeStore", package: "AutomergeStore"),
                .product(name: "SQLiteStore", package: "SQLiteStore"),
                .product(name: "StorageApi", package: "StorageApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
