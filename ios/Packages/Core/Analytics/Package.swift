// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Analytics",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Analytics",
            targets: ["Analytics"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/hmlongco/Factory", from: "2.3.0"),
        .package(path: "../CoreUtilities")
    ],
    targets: [
        .target(
            name: "Analytics",
            dependencies: [
                .product(name: "Factory", package: "Factory"),
                .product(name: "CoreUtilities", package: "CoreUtilities")
            ],
            path: "Sources/Analytics"
        ),
        .testTarget(
            name: "AnalyticsTests",
            dependencies: [
                "Analytics",
                .product(name: "CoreUtilities", package: "CoreUtilities")
            ],
            path: "Tests/AnalyticsTests"
        )
    ],
    swiftLanguageModes: [.v5]
)
