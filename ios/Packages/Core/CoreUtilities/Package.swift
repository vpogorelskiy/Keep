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
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1"),
        .package(path: "../../Support/TestSupport")
    ],
    targets: [
        .target(
            name: "CoreUtilities",
            dependencies: [
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "CoreUtilitiesTests",
            dependencies: ["CoreUtilities", "TestSupport"]
        )
    ],
    swiftLanguageModes: [.v5]
)
