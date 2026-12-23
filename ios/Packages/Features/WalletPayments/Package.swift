// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WalletPayments",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "WalletPayments",
            targets: ["WalletPayments"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/CombineCompat"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Support/TestSupport"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../TransactionsApi"),
        .package(path: "../AccountsApi"),
        .package(path: "../CurrenciesApi"),
        .package(path: "../CategoriesApi"),
        .package(path: "../WalletPaymentsApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "WalletPayments",
            dependencies: [
                "CombineCompat",
                "CoreDomain",
                "CoreUtilities",
                "Assets",
                "Analytics",
                "CoreUI",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "WalletPaymentsApi", package: "WalletPaymentsApi"),
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "WalletPaymentsTests",
            dependencies: [
                "WalletPayments",
                "Assets",
                "CoreDomain",
                "CoreUtilities",
                "TestSupport",
                "Analytics",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "WalletPaymentsApi", package: "WalletPaymentsApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
