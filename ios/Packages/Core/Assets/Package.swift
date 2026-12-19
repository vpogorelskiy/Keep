// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Assets",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Assets",
            targets: ["Assets"]
        )
    ],
    dependencies: [],
    targets: [
        .target(
            name: "Assets",
            dependencies: [],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "AssetsTests",
            dependencies: ["Assets"]
        )
    ]
)
