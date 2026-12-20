// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ExportApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "ExportApi", targets: ["ExportApi"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/CoreDomain")
    ],
    targets: [
        .target(
            name: "ExportApi",
            dependencies: [
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "CoreDomain", package: "CoreDomain")
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
