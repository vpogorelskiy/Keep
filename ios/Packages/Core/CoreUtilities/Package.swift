// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CoreUtilities",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "CoreUtilities",
            targets: ["CoreUtilities"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/hmlongco/Factory", from: "2.3.0")
    ],
    targets: [
        .target(
            name: "CoreUtilities",
            dependencies: [
                .product(name: "Factory", package: "Factory")
            ],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "CoreUtilitiesTests",
            dependencies: ["CoreUtilities"]
        )
    ],
    swiftLanguageModes: [.v5]
)
