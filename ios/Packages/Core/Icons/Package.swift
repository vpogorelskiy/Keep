// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Icons",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Icons",
            targets: ["Icons"]
        )
    ],
    dependencies: [
        .package(path: "../Assets"),
        .package(path: "../CoreUtilities"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Icons",
            dependencies: [
                "Assets",
                "CoreUtilities",
                .product(name: "FactoryKit", package: "Factory")
            ],
            path: "Sources/Icons",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "IconsTests",
            dependencies: ["Icons", "Assets", "CoreUtilities"],
            path: "Tests/IconsTests",
            exclude: ["Fixtures"]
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
    for target in package.targets where target.name == "Icons" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "SkipFuseUI", package: "skip-fuse-ui")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
