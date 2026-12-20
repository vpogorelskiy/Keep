// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PreviewMocks",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "PreviewMocks",
            targets: ["PreviewMocks"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Features/AccountsApi"),
        .package(path: "../../Features/CategoriesApi"),
        .package(path: "../../Features/CurrenciesApi")
    ],
    targets: [
        .target(
            name: "PreviewMocks",
            dependencies: [
                "CoreDomain",
                "CoreUtilities",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
