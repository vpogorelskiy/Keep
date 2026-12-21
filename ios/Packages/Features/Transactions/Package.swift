// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Transactions",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Transactions",
            targets: ["Transactions"]
        ),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/Icons"),
        .package(path: "../../Support/PreviewMocks"),
        .package(path: "../../Services/AppReview"),
        .package(path: "../../Services/StorageApi"),
        .package(path: "../AccountsApi"),
        .package(path: "../CategoriesApi"),
        .package(path: "../CurrenciesApi"),
        .package(path: "../FavoritesApi"),
        .package(path: "../HelpApi"),
        .package(path: "../RecurringApi"),
        .package(path: "../TagsApi"),
        .package(path: "../TransactionsApi"),
        .package(path: "../WalletPaymentsApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Support/TestSupport"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Transactions",
            dependencies: [
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Assets",
                "Icons",
                "PreviewMocks",
                "AppReview",
                "StorageApi",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "FavoritesApi", package: "FavoritesApi"),
                .product(name: "HelpApi", package: "HelpApi"),
                .product(name: "RecurringApi", package: "RecurringApi"),
                .product(name: "TagsApi", package: "TagsApi"),
                .product(name: "WalletPaymentsApi", package: "WalletPaymentsApi"),
                "Analytics",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "TransactionsTests",
            dependencies: [
                "Transactions",
                "TestSupport",
                "Analytics",
                "StorageApi",
                .product(name: "HelpApi", package: "HelpApi"),
                .product(name: "RecurringApi", package: "RecurringApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "WalletPaymentsApi", package: "WalletPaymentsApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
// Android builds the list only: the Add form, the views factory and what only they need stay out.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    let shared = [
        "Core/Analytics", "Core/Assets", "Core/CoreDomain", "Core/CoreUI", "Core/CoreUtilities", "Core/Icons",
        "Features/AccountsApi", "Features/CategoriesApi", "Features/CurrenciesApi", "Features/RecurringApi",
        "Features/TransactionsApi", "Services/StorageApi"
    ]
    package.dependencies = shared.map { .package(path: "../../\($0)") } + [
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1"),
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0"),
        .package(url: "https://github.com/OpenCombine/OpenCombine.git", from: "0.14.0")
    ]
    package.targets = [
        .target(
            name: "Transactions",
            dependencies: shared.map { $0.split(separator: "/") }.map { parts in
                .product(name: String(parts[1]), package: String(parts[1]))
            } + [
                .product(name: "FactoryKit", package: "Factory"),
                .product(name: "SkipFuse", package: "skip-fuse"),
                .product(name: "SkipFuseUI", package: "skip-fuse-ui"),
                .product(name: "OpenCombine", package: "OpenCombine"),
                .product(name: "OpenCombineDispatch", package: "OpenCombine")
            ],
            exclude: ["UI/Add", "UI/TransactionsViewsFactoryImpl.swift"],
            resources: [.process("Resources")],
            // Previews need PreviewMocks, which this manifest leaves out, also from the Apple pass of an Android build.
            swiftSettings: [.define("KEEP_ANDROID")],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        )
    ]
}
