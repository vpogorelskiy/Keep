// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AccountsApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "AccountsApi", targets: ["AccountsApi"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../IconPickerApi")
    ],
    targets: [
        .target(
            name: "AccountsApi",
            dependencies: [
                "CoreDomain",
                "CoreUI",
                .product(name: "IconPickerApi", package: "IconPickerApi")
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
