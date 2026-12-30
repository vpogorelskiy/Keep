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
        .package(path: "../../../../shared/Core/CoreDomain"),
        .package(path: "../../../../shared/Core/CoreUI"),
        .package(path: "../../../../shared/Core/CoreUtilities"),
        .package(path: "../../../../shared/Core/Assets"),
        .package(path: "../../../../shared/Features/AccountsApi"),
        .package(path: "../../../../shared/Features/CurrenciesApi"),
        .package(path: "../../../../shared/Support/TestSupport"),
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
