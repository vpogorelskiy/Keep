// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HelpApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "HelpApi", targets: ["HelpApi"])
    ],
    dependencies: [
        .package(path: "../../Core/Assets"),
        .package(url: "https://github.com/hmlongco/Factory", from: "2.3.0")
    ],
    targets: [
        .target(
            name: "HelpApi",
            dependencies: [
                "Assets",
                .product(name: "Factory", package: "Factory")
            ],
            resources: [.process("Resources")]
        )
    ],
    swiftLanguageModes: [.v5]
)
