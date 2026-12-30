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
        .package(path: "../../../../shared/Packages/Support/TestSupport"),
        .package(path: "../../../../shared/Packages/Core/CoreDomain"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Services/StorageApi"),
        .package(path: "../../../../shared/Packages/Features/ExportApi"),
        .package(path: "../../../../shared/Packages/Features/TransactionsApi"),
        .package(path: "../../../../shared/Packages/Core/Analytics"),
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
