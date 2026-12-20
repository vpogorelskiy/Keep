// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CategoriesApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "CategoriesApi", targets: ["CategoriesApi"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../IconPickerApi")
    ],
    targets: [
        .target(
            name: "CategoriesApi",
            dependencies: [
                "CoreDomain",
                "CoreUI",
                .product(name: "IconPickerApi", package: "IconPickerApi")
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
