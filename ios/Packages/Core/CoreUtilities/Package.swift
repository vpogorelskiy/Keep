// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CoreUtilities",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "CoreUtilities",
            targets: ["CoreUtilities"]
        )
    ],
    dependencies: [
        .package(path: "../CombineCompat"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1"),
        .package(path: "../../Support/TestSupport")
    ],
    targets: [
        .target(
            name: "CoreUtilities",
            dependencies: [
                "CombineCompat",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "CoreUtilitiesTests",
            dependencies: ["CombineCompat", "CoreUtilities", "TestSupport"]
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
    for target in package.targets where target.name == "CoreUtilities" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
