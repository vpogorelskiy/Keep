// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IconPicker",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "IconPicker",
            targets: ["IconPicker"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/Icons"),
        .package(path: "../IconPickerApi")
    ],
    targets: [
        .target(
            name: "IconPicker",
            dependencies: [
                .product(name: "IconPickerApi", package: "IconPickerApi"),
                "Assets",
                "CoreUI",
                "Icons"
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "IconPickerTests",
            dependencies: ["IconPicker", "Icons"]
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
    for target in package.targets where target.name == "IconPicker" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "SkipFuseUI", package: "skip-fuse-ui")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
