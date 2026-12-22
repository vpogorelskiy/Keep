// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Export",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Export",
            targets: ["Export"]
        ),
    ],
    dependencies: [
        .package(path: "../../Support/TestSupport"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Services/StorageApi"),
        .package(path: "../ExportApi"),
        .package(path: "../TransactionsApi"),
        .package(path: "../../Core/Analytics"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Export",
            dependencies: [
                .product(name: "ExportApi", package: "ExportApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Assets",
                "StorageApi",
                "Analytics",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "ExportTests",
            dependencies: [
                "Export",
                "Assets",
                "TestSupport",
                .product(name: "TransactionsApi", package: "TransactionsApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
