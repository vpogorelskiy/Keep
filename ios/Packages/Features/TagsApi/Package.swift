// swift-tools-version: 6.0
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
    ],
    swiftLanguageModes: [.v5]
)
