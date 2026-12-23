// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Recurring",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Recurring",
            targets: ["Recurring"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/CombineCompat"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/Icons"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Support/TestSupport"),
        .package(path: "../../Services/StorageApi"),
        .package(path: "../AccountsApi"),
        .package(path: "../CategoriesApi"),
        .package(path: "../RecurringApi"),
        .package(path: "../TagsApi"),
        .package(path: "../TransactionsApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Recurring",
            dependencies: [
                "CombineCompat",
                .product(name: "RecurringApi", package: "RecurringApi"),
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Assets",
                "Icons",
                "Analytics",
                "StorageApi",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "TagsApi", package: "TagsApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "RecurringTests",
            dependencies: [
                "Recurring",
                "TestSupport",
                "Analytics",
                "CoreDomain",
                "StorageApi",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "RecurringApi", package: "RecurringApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
