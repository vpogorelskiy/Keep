// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Monetization",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Monetization",
            targets: ["Monetization"]
        ),
        .library(
            name: "MonetizationApi",
            targets: ["MonetizationApi"]
        )
    ],
    dependencies: [
        .package(path: "../../../../shared/Packages/Core/Analytics"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Support/TestSupport"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "MonetizationApi",
            dependencies: []
        ),
        .target(
            name: "Monetization",
            dependencies: [
                "MonetizationApi",
                "Analytics",
                "CoreUI",
                "Assets",
                "CoreUtilities",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")],
            swiftSettings: [
                // Packages don't inherit the app target's flags. Debug gets the mock donation service
                // here; Beta and Release use StoreKit, with the product ids of their build configuration
                // (ADR 0045, 0060).
                .define("USE_MOCK_IAP", .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "MonetizationTests",
            dependencies: ["Monetization", "MonetizationApi", "Analytics", "Assets", "CoreUtilities", "TestSupport"],
            resources: [.copy("Resources/Products.storekit")],
            swiftSettings: [
                .define("USE_MOCK_IAP", .when(configuration: .debug))
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
