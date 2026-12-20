// swift-tools-version: 6.0
import PackageDescription

/// App lock (ADR 0035): Face ID, Touch ID or the device passcode before the app shows data, and a
/// privacy cover for the app switcher. `AppLockApi` holds the types Settings needs to show the option.
let package = Package(
    name: "AppLock",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "AppLock",
            targets: ["AppLock"]
        ),
        .library(
            name: "AppLockApi",
            targets: ["AppLockApi"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "AppLockApi",
            dependencies: []
        ),
        .target(
            name: "AppLock",
            dependencies: [
                "AppLockApi",
                "Analytics",
                "Assets",
                "CoreUI",
                "CoreUtilities",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "AppLockTests",
            dependencies: ["AppLock", "AppLockApi", "Analytics", "Assets", "CoreUtilities", "TestSupport"]
        )
    ],
    swiftLanguageModes: [.v5]
)
