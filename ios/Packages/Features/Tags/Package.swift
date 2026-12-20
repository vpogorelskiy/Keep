// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Tags",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Tags",
            targets: ["Tags"]
        ),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Services/StorageApi"),
        .package(path: "../TagsApi"),
        .package(path: "../TransactionsApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Support/TestSupport"),
        .package(url: "https://github.com/hmlongco/Factory", from: "2.3.0")
    ],
    targets: [
        .target(
            name: "Tags",
            dependencies: [
                .product(name: "TagsApi", package: "TagsApi"),
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Assets",
                "StorageApi",
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                "Analytics",
                .product(name: "Factory", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "TagsTests",
            dependencies: [
                "Tags",
                .product(name: "TagsApi", package: "TagsApi"),
                "CoreDomain",
                "CoreUtilities",
                "Analytics",
                "StorageApi",
                "TestSupport",
                .product(name: "Factory", package: "Factory")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
