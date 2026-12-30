// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Budgets",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Budgets",
            targets: ["Budgets"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Support/TestSupport"),
        .package(path: "../../Services/StorageApi"),
        .package(path: "../BudgetsApi"),
        .package(path: "../AccountsApi"),
        .package(path: "../CategoriesApi"),
        .package(path: "../CurrenciesApi"),
        .package(path: "../TransactionsApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Budgets",
            dependencies: [
                .product(name: "BudgetsApi", package: "BudgetsApi"),
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Assets",
                "Analytics",
                "StorageApi",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "BudgetsTests",
            dependencies: [
                "Budgets",
                "TestSupport",
                "CoreDomain",
                "CoreUI",
                "Analytics",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "BudgetsApi", package: "BudgetsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    package.dependencies += [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0")
    ]
    for target in package.targets where target.name == "Budgets" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "SkipFuseUI", package: "skip-fuse-ui")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
