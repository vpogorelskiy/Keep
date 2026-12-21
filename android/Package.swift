// swift-tools-version: 6.1
// The Android app, built with Skip Fuse (ADR 0076). Build it with the scripts in scripts/: they set
// KEEP_ANDROID, without which the shared packages below declare nothing for Android.
import PackageDescription

let package = Package(
    name: "android",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "Keep", type: .dynamic, targets: ["Keep"])
    ],
    dependencies: [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0"),
        .package(path: "../ios/Packages/Core/CoreDomain"),
        .package(path: "../ios/Packages/Core/CoreUtilities"),
        .package(path: "../ios/Packages/Services/StorageApi"),
        .package(path: "../ios/Packages/Services/AutomergeStore")
    ],
    targets: [
        .target(
            name: "Keep",
            dependencies: [
                .product(name: "SkipFuseUI", package: "skip-fuse-ui"),
                .product(name: "CoreDomain", package: "CoreDomain"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "StorageApi", package: "StorageApi"),
                .product(name: "AutomergeStore", package: "AutomergeStore")
            ],
            resources: [.process("Resources")],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        )
    ]
)
