// swift-tools-version: 6.0
import PackageDescription

// Each app ships the license list of the libraries it links.
let otherPlatformsLicenses = Context.environment["KEEP_ANDROID"] == "1" ? "Resources/Licenses" : "Resources/LicensesAndroid"

let package = Package(
    name: "About",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "About", targets: ["About"])
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Services/MonetizationApi"),
        .package(path: "../AboutApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "About",
            dependencies: [
                .product(name: "AboutApi", package: "AboutApi"),
                "Analytics",
                "Assets",
                "CoreUI",
                "CoreUtilities",
                "MonetizationApi",
                .product(name: "FactoryKit", package: "Factory")
            ],
            exclude: [otherPlatformsLicenses],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "AboutTests",
            dependencies: [
                "About",
                .product(name: "AboutApi", package: "AboutApi"),
                "Assets",
                "CoreUI"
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
    for target in package.targets where target.name == "About" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "SkipFuseUI", package: "skip-fuse-ui")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
