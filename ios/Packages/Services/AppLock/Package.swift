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
        .package(path: "../../../../shared/Services/AppLockApi"),
        .package(path: "../../../../shared/Core/Analytics"),
        .package(path: "../../../../shared/Core/Assets"),
        .package(path: "../../../../shared/Core/CoreUI"),
        .package(path: "../../../../shared/Core/CoreUtilities"),
        .package(path: "../../../../shared/Support/TestSupport"),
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
