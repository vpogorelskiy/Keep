// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DevTools",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "DevTools",
            targets: ["DevTools"]
        )
    ],
    dependencies: [
        .package(path: "../../../../shared/Packages/Core/CoreDomain"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Services/StorageApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "DevTools",
            dependencies: [
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "StorageApi",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")],
            swiftSettings: [
                // Developer tools: Debug gets them here, Beta from Fastlane (ADR 0034).
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "DevToolsTests",
            dependencies: ["DevTools", "CoreDomain"],
            swiftSettings: [
                // Tests exercise the developer tools themselves, which exist in Debug and Beta.
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
