// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FavoritesApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "FavoritesApi", targets: ["FavoritesApi"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI")
    ],
    targets: [
        .target(
            name: "FavoritesApi",
            dependencies: [
                "CoreDomain",
                "CoreUI"
            ]
        ),
    ]
)
