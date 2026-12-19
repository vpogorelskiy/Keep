// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CurrenciesApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "CurrenciesApi", targets: ["CurrenciesApi"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreUI")
    ],
    targets: [
        .target(
            name: "CurrenciesApi",
            dependencies: ["CoreUI"]
        ),
    ]
)
