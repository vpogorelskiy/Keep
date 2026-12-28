// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LocalFileStorage",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "LocalFileStorage", targets: ["LocalFileStorage"])
    ],
    dependencies: [
        .package(path: "../AutomergeStoreApi"),
        .package(path: "../StorageApi"),
        .package(path: "../../Core/CoreUtilities")
    ],
    targets: [
        .target(
            name: "LocalFileStorage",
            dependencies: ["AutomergeStoreApi", "StorageApi", "CoreUtilities"]
        ),
        .testTarget(
            name: "LocalFileStorageTests",
            dependencies: ["LocalFileStorage", "AutomergeStoreApi", "StorageApi"]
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
    for target in package.targets where target.name == "LocalFileStorage" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
