// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AutomergeStore",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "AutomergeStore",
            targets: ["AutomergeStore"]
        ),
    ],
    dependencies: [
        .package(path: "../AutomergeStoreApi"),
        .package(path: "../StorageApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport"),
        .package(url: "https://github.com/automerge/automerge-swift", from: "0.6.1")
    ],
    targets: [
        .target(
            name: "AutomergeStore",
            dependencies: [
                "Analytics",
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                "StorageApi",
                "CoreUtilities",
                .product(name: "Automerge", package: "automerge-swift")
            ],
            swiftSettings: [
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "AutomergeStoreTests",
            dependencies: [
                "AutomergeStore",
                "Analytics",
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                .product(name: "Automerge", package: "automerge-swift"),
                "CoreDomain",
                "StorageApi",
                "TestSupport"
            ],
            swiftSettings: [
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
