// swift-tools-version: 6.0
import PackageDescription

/// What the screens need to offer a donation (ADR 0045). The store and the donation screen are `Monetization`, in ios/.
let package = Package(
    name: "MonetizationApi",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "MonetizationApi", targets: ["MonetizationApi"])
    ],
    dependencies: [
        .package(path: "../../Core/Analytics")
    ],
    targets: [
        .target(name: "MonetizationApi", dependencies: ["Analytics"])
    ],
    swiftLanguageModes: [.v5]
)

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    package.dependencies += [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0")
    ]
    for target in package.targets where target.name == "MonetizationApi" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "SkipFuseUI", package: "skip-fuse-ui")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
