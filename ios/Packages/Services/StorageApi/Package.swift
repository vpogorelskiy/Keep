// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StorageApi",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "StorageApi",
            targets: ["StorageApi"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "StorageApi",
            dependencies: [
                .product(name: "CoreDomain", package: "CoreDomain"),
                .product(name: "FactoryKit", package: "Factory")
            ],
            swiftSettings: [
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "StorageApiTests",
            dependencies: ["StorageApi"]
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
    for target in package.targets where target.name == "StorageApi" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "OpenCombine", package: "OpenCombine")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
