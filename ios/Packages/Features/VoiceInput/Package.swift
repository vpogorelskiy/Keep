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
        .package(path: "../../../../shared/Core/CoreDomain"),
        .package(path: "../../../../shared/Core/CoreUI"),
        .package(path: "../../../../shared/Core/Assets"),
        .package(path: "../../../../shared/Core/CoreUtilities"),
        .package(path: "../../../../shared/Features/AccountsApi"),
        .package(path: "../../../../shared/Features/CategoriesApi"),
        .package(path: "../../../../shared/Features/TagsApi"),
        .package(path: "../../../../shared/Features/TransactionsApi"),
        .package(path: "../../../../shared/Features/VoiceInputApi"),
        .package(path: "../../../../shared/Core/Analytics"),
        .package(path: "../../../../shared/Support/TestSupport"),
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
