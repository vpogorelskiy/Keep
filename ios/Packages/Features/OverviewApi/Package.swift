// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OverviewApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "OverviewApi", targets: ["OverviewApi"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
    ],
    targets: [
        .target(
            name: "OverviewApi",
            dependencies: [
                "CoreDomain",
                "CoreUI",
            ]
        ),
    ]
)
