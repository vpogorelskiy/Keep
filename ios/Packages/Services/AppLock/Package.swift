// swift-tools-version: 6.0
import PackageDescription

/// App lock (ADR 0035): Face ID, Touch ID or the device passcode before the app shows data, and a
/// privacy cover for the app switcher. iOS only; `AppLockApi`, in shared/, holds the types Settings needs to show the option.
let package = Package(
    name: "AppLock",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "AppLock",
            targets: ["AppLock"]
        )
    ],
    dependencies: [
        .package(path: "../../../../shared/Packages/Services/AppLockApi"),
        .package(path: "../../../../shared/Packages/Core/Analytics"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Support/TestSupport"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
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
