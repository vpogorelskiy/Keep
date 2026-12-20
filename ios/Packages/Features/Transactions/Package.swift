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
