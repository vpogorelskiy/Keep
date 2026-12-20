// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Currencies",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Currencies",
            targets: ["Currencies"]
        ),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../AccountsApi"),
        .package(path: "../CurrenciesApi"),
        .package(path: "../../Support/TestSupport"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Currencies",
            dependencies: [
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Assets",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "CurrenciesTests",
            dependencies: ["Currencies", "AccountsApi", "CoreDomain", "CoreUtilities", "Assets", "TestSupport"],
            resources: [.process("Resources")]
        )
    ],
    swiftLanguageModes: [.v5]
)
