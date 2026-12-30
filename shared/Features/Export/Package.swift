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
        .package(path: "../../../../shared/Support/TestSupport"),
        .package(path: "../../../../shared/Core/CoreDomain"),
        .package(path: "../../../../shared/Core/CoreUI"),
        .package(path: "../../../../shared/Core/CoreUtilities"),
        .package(path: "../../../../shared/Core/Assets"),
        .package(path: "../../../../shared/Services/StorageApi"),
        .package(path: "../../../../shared/Features/ExportApi"),
        .package(path: "../../../../shared/Features/TransactionsApi"),
        .package(path: "../../../../shared/Core/Analytics"),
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
