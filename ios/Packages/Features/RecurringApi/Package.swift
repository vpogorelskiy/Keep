// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RecurringApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "RecurringApi", targets: ["RecurringApi"])
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/Assets")
    ],
    targets: [
        .target(
            name: "RecurringApi",
            dependencies: [
                "CoreDomain",
                "CoreUI",
                "Assets"
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
