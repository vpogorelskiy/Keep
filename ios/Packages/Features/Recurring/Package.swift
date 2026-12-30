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
        .package(path: "../../../../shared/Packages/Core/CoreDomain"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Core/Icons"),
        .package(path: "../../../../shared/Packages/Core/Analytics"),
        .package(path: "../../../../shared/Packages/Support/TestSupport"),
        .package(path: "../../../../shared/Packages/Services/StorageApi"),
        .package(path: "../../../../shared/Packages/Features/AccountsApi"),
        .package(path: "../../../../shared/Packages/Features/CategoriesApi"),
        .package(path: "../../../../shared/Packages/Features/RecurringApi"),
        .package(path: "../../../../shared/Packages/Features/TagsApi"),
        .package(path: "../../../../shared/Packages/Features/TransactionsApi"),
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
