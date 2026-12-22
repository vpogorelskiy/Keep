// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CombineCompat",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "CombineCompat",
            targets: ["CombineCompat"]
        )
    ],
    dependencies: [
        .package(path: "../../Support/TestSupport")
    ],
    targets: [
        .target(
            name: "CombineCompat"
        ),
        .testTarget(
            name: "CombineCompatTests",
            dependencies: [
                "CombineCompat",
                "TestSupport"
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
// This is the one manifest that names OpenCombine: every other package depends on CombineCompat.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    package.dependencies += [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0"),
        .package(url: "https://github.com/OpenCombine/OpenCombine.git", from: "0.14.0")
    ]
    for target in package.targets where target.name == "CombineCompat" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "OpenCombine", package: "OpenCombine"),
            .product(name: "OpenCombineDispatch", package: "OpenCombine"),
            .product(name: "OpenCombineFoundation", package: "OpenCombine")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
