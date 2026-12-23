// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Overview",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Overview",
            targets: ["Overview"]
        ),
    ],
    dependencies: [
        .package(path: "../../Core/CombineCompat"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../AccountsApi"),
        .package(path: "../CategoriesApi"),
        .package(path: "../CurrenciesApi"),
        .package(path: "../OverviewApi"),
        .package(path: "../TransactionsApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Support/TestSupport")
    ],
    targets: [
        .target(
            name: "Overview",
            dependencies: [
                "CombineCompat",
                .product(name: "OverviewApi", package: "OverviewApi"),
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Assets",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                "Analytics"
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "OverviewTests",
            dependencies: [
                "Overview",
                "CombineCompat",
                .product(name: "OverviewApi", package: "OverviewApi"),
                "Assets",
                "CoreDomain",
                "CoreUtilities",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                "TestSupport"
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
