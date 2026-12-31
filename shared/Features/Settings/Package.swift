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
        .package(path: "../../Support/TestSupport"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Services/StorageApi"),
        .package(path: "../../Services/AppLockApi"),
        .package(path: "../../Services/MonetizationApi"),
        .package(path: "../CurrenciesApi"),
        .package(path: "../HelpApi"),
        .package(path: "../SettingsApi"),
        .package(path: "../../Core/Analytics"),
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
                "MonetizationApi",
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

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    package.dependencies += [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0")
    ]
    for target in package.targets where target.name == "Settings" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "SkipFuseUI", package: "skip-fuse-ui")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
