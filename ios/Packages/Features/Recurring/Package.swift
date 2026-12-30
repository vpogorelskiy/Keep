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
        .package(path: "../../../../shared/Core/CoreDomain"),
        .package(path: "../../../../shared/Core/CoreUI"),
        .package(path: "../../../../shared/Core/CoreUtilities"),
        .package(path: "../../../../shared/Core/Assets"),
        .package(path: "../../../../shared/Core/Icons"),
        .package(path: "../../../../shared/Core/Analytics"),
        .package(path: "../../../../shared/Support/TestSupport"),
        .package(path: "../../../../shared/Services/StorageApi"),
        .package(path: "../../../../shared/Features/AccountsApi"),
        .package(path: "../../../../shared/Features/CategoriesApi"),
        .package(path: "../../../../shared/Features/RecurringApi"),
        .package(path: "../../../../shared/Features/TagsApi"),
        .package(path: "../../../../shared/Features/TransactionsApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Recurring",
            dependencies: [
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
