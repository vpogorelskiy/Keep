// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AboutApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "AboutApi", targets: ["AboutApi"])
    ],
    dependencies: [
        .package(path: "../../Core/CoreUI")
    ],
    targets: [
        .target(
            name: "AboutApi",
            dependencies: ["CoreUI"]
        )
    ]
)
