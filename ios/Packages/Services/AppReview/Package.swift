// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppReview",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "AppReview", targets: ["AppReview"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreUtilities"),
        .package(url: "https://github.com/hmlongco/Factory", from: "2.3.0"),
    ],
    targets: [
        .target(
            name: "AppReview",
            dependencies: [
                "CoreUtilities",
                .product(name: "Factory", package: "Factory"),
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
