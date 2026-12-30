// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VoiceInput",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "VoiceInput",
            targets: ["VoiceInput"]
        ),
    ],
    dependencies: [
        .package(path: "../../../../shared/Packages/Core/CoreDomain"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Features/AccountsApi"),
        .package(path: "../../../../shared/Packages/Features/CategoriesApi"),
        .package(path: "../../../../shared/Packages/Features/TagsApi"),
        .package(path: "../../../../shared/Packages/Features/TransactionsApi"),
        .package(path: "../../../../shared/Packages/Features/VoiceInputApi"),
        .package(path: "../../../../shared/Packages/Core/Analytics"),
        .package(path: "../../../../shared/Packages/Support/TestSupport"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "VoiceInput",
            dependencies: [
                "CoreDomain",
                "CoreUI",
                "Assets",
                "CoreUtilities",
                .product(name: "VoiceInputApi", package: "VoiceInputApi"),
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "TagsApi", package: "TagsApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                "Analytics",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "VoiceInputTests",
            dependencies: [
                "VoiceInput",
                "Assets",
                "CoreUtilities",
                "TestSupport",
                .product(name: "VoiceInputApi", package: "VoiceInputApi"),
                .product(name: "TagsApi", package: "TagsApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
