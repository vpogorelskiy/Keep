// swift-tools-version: 6.0
import PackageDescription

/// The types Settings needs to show the app lock option (ADR 0035). The lock itself is `AppLock`, in ios/.
let package = Package(
    name: "AppLockApi",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "AppLockApi", targets: ["AppLockApi"])
    ],
    targets: [
        .target(name: "AppLockApi")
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
    for target in package.targets where target.name == "AppLockApi" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
