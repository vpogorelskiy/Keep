// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Help",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Help",
            targets: ["Help"]
        )
    ],
    dependencies: [
        .package(path: "../../../../shared/Core/Analytics"),
        .package(path: "../../../../shared/Core/Assets"),
        .package(path: "../../../../shared/Core/CoreUI"),
        .package(path: "../../../../shared/Core/CoreUtilities"),
        .package(path: "../../../../shared/Features/HelpApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Help",
            dependencies: [
                .product(name: "HelpApi", package: "HelpApi"),
                "Analytics",
                "Assets",
                "CoreUI",
                "CoreUtilities",
                .product(name: "FactoryKit", package: "Factory")
            ]
        ),
        .testTarget(
            name: "HelpTests",
            dependencies: [
                "Help",
                "Analytics",
                .product(name: "HelpApi", package: "HelpApi"),
                .product(name: "FactoryKit", package: "Factory")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
