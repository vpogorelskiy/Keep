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
        .package(path: "../../Core/CoreUtilities")
    ],
    targets: [
        .target(
            name: "HelpApi",
            dependencies: [
                "Assets",
                "CoreUtilities"
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "HelpApiTests",
            dependencies: ["HelpApi"]
        )
    ],
    swiftLanguageModes: [.v5]
)
