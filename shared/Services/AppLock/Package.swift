// swift-tools-version: 6.0
import PackageDescription

/// App lock (ADR 0035, 0090): biometrics or the device passcode before the app shows data, and a privacy cover for the
/// app switcher. The state, the policy and the screens are shared. iOS's authentication and window are here too, behind
/// `#if os(iOS)`; Android's are in android/. `AppLockApi` holds the types Settings needs to show the option.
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
        .package(path: "../AppLockApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport"),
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

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
// SkipFuseUI comes through CoreUI. Declaring it here too makes Skip rename the `SwiftUI` module, and the tests' build
// fails at random with "no such module 'SwiftUI'" in a dependency.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    package.dependencies += [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0")
    ]
    for target in package.targets where target.name == "AppLock" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
