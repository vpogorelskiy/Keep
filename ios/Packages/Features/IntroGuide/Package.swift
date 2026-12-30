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
        .package(path: "../../../../shared/Core/Analytics"),
        .package(path: "../../../../shared/Core/Assets"),
        .package(path: "../../../../shared/Core/CoreUI"),
        .package(path: "../../../../shared/Core/CoreUtilities"),
        .package(path: "../../../../shared/Support/TestSupport"),
        .package(path: "../../../../shared/Features/IntroGuideApi"),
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
