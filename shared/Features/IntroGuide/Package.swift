// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IntroGuide",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "IntroGuide",
            targets: ["IntroGuide"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport"),
        .package(path: "../IntroGuideApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "IntroGuide",
            dependencies: [
                .product(name: "IntroGuideApi", package: "IntroGuideApi"),
                "Analytics",
                "Assets",
                "CoreUI",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "IntroGuideTests",
            dependencies: [
                "IntroGuide",
                "Analytics",
                "CoreUtilities",
                "TestSupport",
                .product(name: "IntroGuideApi", package: "IntroGuideApi")
            ]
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
    for target in package.targets where target.name == "IntroGuide" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
