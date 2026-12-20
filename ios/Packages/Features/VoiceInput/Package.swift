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
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../AccountsApi"),
        .package(path: "../CategoriesApi"),
        .package(path: "../TagsApi"),
        .package(path: "../TransactionsApi"),
        .package(path: "../VoiceInputApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Support/TestSupport"),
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
