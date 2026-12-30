// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SharedAccess",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "SharedAccess",
            targets: ["SharedAccess"]
        )
    ],
    dependencies: [
        .package(path: "../SharedAccessApi"),
        .package(path: "../SettingsApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport"),
        .package(path: "../../Services/StorageApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "SharedAccess",
            dependencies: [
                .product(name: "SharedAccessApi", package: "SharedAccessApi"),
                .product(name: "SettingsApi", package: "SettingsApi"),
                "Analytics",
                "Assets",
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "StorageApi",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "SharedAccessTests",
            dependencies: [
                "SharedAccess",
                .product(name: "SharedAccessApi", package: "SharedAccessApi"),
                .product(name: "SettingsApi", package: "SettingsApi"),
                "Analytics",
                "CoreDomain",
                "StorageApi",
                "TestSupport"
            ]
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
    for target in package.targets where target.name == "SharedAccess" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "SkipFuseUI", package: "skip-fuse-ui")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
