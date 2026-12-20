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
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "HelpApi",
            dependencies: [
                "Assets",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        )
    ],
    swiftLanguageModes: [.v5]
)
