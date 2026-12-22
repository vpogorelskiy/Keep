// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Analytics",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Analytics",
            targets: ["Analytics"]
        )
    ],
    dependencies: [
        .package(path: "../CombineCompat"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1"),
        .package(path: "../CoreUtilities")
    ],
    targets: [
        .target(
            name: "Analytics",
            dependencies: [
                "CombineCompat",
                .product(name: "FactoryKit", package: "Factory"),
                .product(name: "CoreUtilities", package: "CoreUtilities")
            ],
            path: "Sources/Analytics"
        ),
        .testTarget(
            name: "AnalyticsTests",
            dependencies: [
                "Analytics",
                .product(name: "CoreUtilities", package: "CoreUtilities")
            ],
            path: "Tests/AnalyticsTests"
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
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0")
    ]
    for target in package.targets where target.name == "Analytics" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "SkipFuseUI", package: "skip-fuse-ui")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
