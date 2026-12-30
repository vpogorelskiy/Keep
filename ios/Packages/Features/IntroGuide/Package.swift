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
        .package(path: "../../../../shared/Packages/Core/Analytics"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Support/TestSupport"),
        .package(path: "../../../../shared/Packages/Features/IntroGuideApi"),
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
