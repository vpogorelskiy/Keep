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
        .package(path: "../../../../shared/Support/TestSupport"),
        .package(path: "../../../../shared/Core/CoreDomain"),
        .package(path: "../../../../shared/Core/CoreUI"),
        .package(path: "../../../../shared/Core/CoreUtilities"),
        .package(path: "../../../../shared/Core/Assets"),
        .package(path: "../../../../shared/Services/StorageApi"),
        .package(path: "../../../../shared/Services/AppLockApi"),
        .package(path: "../../Services/Monetization"),
        .package(path: "../../../../shared/Features/CurrenciesApi"),
        .package(path: "../../../../shared/Features/HelpApi"),
        .package(path: "../../../../shared/Features/SettingsApi"),
        .package(path: "../../../../shared/Core/Analytics"),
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
