// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IconPickerApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "IconPickerApi", targets: ["IconPickerApi"])
    ],
    dependencies: [
        .package(path: "../../Core/Icons")
    ],
    targets: [
        .target(
            name: "IconPickerApi",
            dependencies: ["Icons"]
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
    // No SkipFuseUI of its own: `import SwiftUI` resolves through Icons. With it, building this package alone
    // fails in Icons with "no such module 'SwiftUI'", because the manifest Skip generates renames that module
    // for the root package's targets only.
    for target in package.targets where target.name == "IconPickerApi" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
