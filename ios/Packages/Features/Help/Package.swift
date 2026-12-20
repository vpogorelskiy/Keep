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
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../HelpApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "2.3.0")
    ],
    targets: [
        .target(
            name: "Help",
            dependencies: [
                .product(name: "HelpApi", package: "HelpApi"),
                "Analytics",
                "CoreUI",
                "CoreUtilities",
                .product(name: "Factory", package: "Factory")
            ]
        ),
        .testTarget(
            name: "HelpTests",
            dependencies: [
                "Help",
                "Analytics",
                .product(name: "HelpApi", package: "HelpApi"),
                .product(name: "Factory", package: "Factory")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
