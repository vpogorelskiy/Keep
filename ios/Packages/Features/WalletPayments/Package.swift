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
        .package(path: "../../../../shared/Packages/Core/CoreDomain"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Support/TestSupport"),
        .package(path: "../../../../shared/Packages/Core/Analytics"),
        .package(path: "../../../../shared/Packages/Features/TransactionsApi"),
        .package(path: "../../../../shared/Packages/Features/AccountsApi"),
        .package(path: "../../../../shared/Packages/Features/CurrenciesApi"),
        .package(path: "../../../../shared/Packages/Features/CategoriesApi"),
        .package(path: "../../../../shared/Packages/Features/WalletPaymentsApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "WalletPayments",
            dependencies: [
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
