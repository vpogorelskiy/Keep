// swift-tools-version: 6.0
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
    ],
    swiftLanguageModes: [.v5]
)
