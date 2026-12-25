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

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    package.dependencies += [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0")
    ]
    // Only the types other modules need build for Android; the lock itself is iOS-only.
    for target in package.targets where target.name == "AppLockApi" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
