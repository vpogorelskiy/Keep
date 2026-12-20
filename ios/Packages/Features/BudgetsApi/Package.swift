// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BudgetsApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "BudgetsApi", targets: ["BudgetsApi"])
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI")
    ],
    targets: [
        .target(
            name: "BudgetsApi",
            dependencies: [
                "CoreDomain",
                "CoreUI"
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
