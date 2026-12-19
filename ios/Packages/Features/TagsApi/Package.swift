// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TagsApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "TagsApi", targets: ["TagsApi"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
    ],
    targets: [
        .target(
            name: "TagsApi",
            dependencies: [
                "CoreDomain",
                "CoreUI",
            ]
        ),
    ]
)
