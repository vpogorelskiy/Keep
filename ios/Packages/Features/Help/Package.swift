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
        .package(path: "../../../../shared/Packages/Core/Analytics"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Features/HelpApi"),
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
