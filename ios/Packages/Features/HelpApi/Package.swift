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
        .package(path: "../../Core/Assets")
    ],
    targets: [
        .target(
            name: "HelpApi",
            dependencies: ["Assets"],
            resources: [.process("Resources")]
        )
    ],
    swiftLanguageModes: [.v5]
)
