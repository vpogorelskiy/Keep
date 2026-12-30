// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Settings",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Settings",
            targets: ["Settings"]
        ),
    ],
    dependencies: [
        .package(path: "../../../../shared/Packages/Support/TestSupport"),
        .package(path: "../../../../shared/Packages/Core/CoreDomain"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Services/StorageApi"),
        .package(path: "../../../../shared/Packages/Services/AppLockApi"),
        .package(path: "../../Services/Monetization"),
        .package(path: "../../../../shared/Packages/Features/CurrenciesApi"),
        .package(path: "../../../../shared/Packages/Features/HelpApi"),
        .package(path: "../../../../shared/Packages/Features/SettingsApi"),
        .package(path: "../../../../shared/Packages/Core/Analytics"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Settings",
            dependencies: [
                .product(name: "SettingsApi", package: "SettingsApi"),
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Assets",
                "StorageApi",
                .product(name: "AppLockApi", package: "AppLockApi"),
                "Monetization",
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "HelpApi", package: "HelpApi"),
                "Analytics",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")],
            swiftSettings: [
                // The Developer section: Debug gets it here, Beta from Fastlane (ADR 0034).
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "SettingsTests",
            dependencies: [
                "Settings",
                "Analytics",
                "CoreDomain",
                "CoreUtilities",
                "TestSupport",
                .product(name: "SettingsApi", package: "SettingsApi"),
                "StorageApi",
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "AppLockApi", package: "AppLockApi"),
                .product(name: "HelpApi", package: "HelpApi"),
                .product(name: "FactoryKit", package: "Factory")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
