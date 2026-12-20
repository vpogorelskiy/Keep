// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TransactionsApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "TransactionsApi", targets: ["TransactionsApi"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
    ],
    targets: [
        .target(
            name: "TransactionsApi",
            dependencies: [
                "CoreDomain",
                "CoreUI",
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
