// swift-tools-version: 6.0
import PackageDescription

// The Android build (KEEP_ANDROID, ADR 0076) uses automerge-swift from a patched copy with its Rust core built for
// Android; the release has the core only as an Apple XCFramework. android/scripts/env.sh sets KEEP_AUTOMERGE_PATH to
// the machine-wide build of android/scripts/build-automerge.sh (ADR 0077); without it, the local checkout of --local.
let automergeSwift: Package.Dependency = Context.environment["KEEP_ANDROID"] == "1"
    ? .package(path: Context.environment["KEEP_AUTOMERGE_PATH"] ?? "../../../../android/automerge/automerge-swift")
    : .package(url: "https://github.com/automerge/automerge-swift", from: "0.6.1")

let package = Package(
    name: "AutomergeStore",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "AutomergeStore",
            targets: ["AutomergeStore"]
        ),
    ],
    dependencies: [
        .package(path: "../AutomergeStoreApi"),
        .package(path: "../StorageApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport"),
        automergeSwift
    ],
    targets: [
        .target(
            name: "AutomergeStore",
            dependencies: [
                "Analytics",
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                "StorageApi",
                "CoreUtilities",
                .product(name: "Automerge", package: "automerge-swift")
            ],
            swiftSettings: [
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "AutomergeStoreTests",
            dependencies: [
                "AutomergeStore",
                "Analytics",
                .product(name: "AutomergeStoreApi", package: "AutomergeStoreApi"),
                .product(name: "Automerge", package: "automerge-swift"),
                "CoreDomain",
                "StorageApi",
                "TestSupport"
            ],
            resources: [.copy("Fixtures")],
            swiftSettings: [
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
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
        .package(url: "https://github.com/OpenCombine/OpenCombine.git", from: "0.14.0")
    ]
    for target in package.targets where target.name == "AutomergeStore" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "OpenCombine", package: "OpenCombine")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
    for target in package.targets where target.name == "AutomergeStoreTests" {
        target.dependencies += [.product(name: "OpenCombine", package: "OpenCombine")]
    }
}
