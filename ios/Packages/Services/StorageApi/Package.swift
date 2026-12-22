// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StorageApi",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "StorageApi",
            targets: ["StorageApi"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUtilities"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "StorageApi",
            dependencies: [
                .product(name: "CoreDomain", package: "CoreDomain"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "FactoryKit", package: "Factory")
            ],
            swiftSettings: [
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "StorageApiTests",
            dependencies: ["StorageApi"]
        )
    ],
    swiftLanguageModes: [.v5]
)
