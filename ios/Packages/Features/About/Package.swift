// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "About",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "About", targets: ["About"])
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Services/Monetization"),
        .package(path: "../AboutApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "About",
            dependencies: [
                .product(name: "AboutApi", package: "AboutApi"),
                "Analytics",
                "Assets",
                "CoreUI",
                "Monetization",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "AboutTests",
            dependencies: [
                "About",
                .product(name: "AboutApi", package: "AboutApi"),
                "Assets",
                "CoreUI"
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
