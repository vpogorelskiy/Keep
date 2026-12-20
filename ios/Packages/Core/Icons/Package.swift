// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Icons",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Icons",
            targets: ["Icons"]
        )
    ],
    dependencies: [
        .package(path: "../Assets"),
        .package(path: "../CoreUtilities"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Icons",
            dependencies: [
                "Assets",
                "CoreUtilities",
                .product(name: "FactoryKit", package: "Factory")
            ],
            path: "Sources/Icons",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "IconsTests",
            dependencies: ["Icons", "Assets", "CoreUtilities"],
            path: "Tests/IconsTests",
            exclude: ["Fixtures"]
        )
    ],
    swiftLanguageModes: [.v5]
)
