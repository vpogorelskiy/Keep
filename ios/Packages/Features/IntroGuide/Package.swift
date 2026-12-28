// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IntroGuide",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "IntroGuide",
            targets: ["IntroGuide"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport"),
        .package(path: "../IntroGuideApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "IntroGuide",
            dependencies: [
                .product(name: "IntroGuideApi", package: "IntroGuideApi"),
                "Analytics",
                "Assets",
                "CoreUI",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "IntroGuideTests",
            dependencies: [
                "IntroGuide",
                "Analytics",
                "CoreUtilities",
                "TestSupport",
                .product(name: "IntroGuideApi", package: "IntroGuideApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
