// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CoreUI",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "CoreUI",
            targets: ["CoreUI"]
        )
    ],
    dependencies: [
        .package(path: "../Assets"),
        .package(path: "../CoreDomain"),
        .package(path: "../Icons")
    ],
    targets: [
        .target(
            name: "CoreUI",
            dependencies: [
                "Assets",
                "CoreDomain",
                "Icons"
            ]
        ),
        .testTarget(
            name: "CoreUITests",
            dependencies: ["CoreUI", "CoreDomain"]
        )
    ],
    swiftLanguageModes: [.v5]
)
