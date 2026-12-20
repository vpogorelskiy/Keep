// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SQLiteStore",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "SQLiteStore",
            targets: ["SQLiteStore"]
        )
    ],
    dependencies: [
        .package(path: "../StorageApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport"),
        .package(url: "https://github.com/groue/GRDB.swift", from: "7.12.0")
    ],
    targets: [
        .target(
            name: "SQLiteStore",
            dependencies: [
                "Analytics",
                "CoreDomain",
                "CoreUtilities",
                "StorageApi",
                .product(name: "GRDB", package: "GRDB.swift")
            ],
            resources: [.process("Resources")],
            swiftSettings: [
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "SQLiteStoreTests",
            dependencies: [
                "SQLiteStore",
                "Analytics",
                "CoreDomain",
                "StorageApi",
                "TestSupport",
                .product(name: "GRDB", package: "GRDB.swift")
            ],
            swiftSettings: [
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
