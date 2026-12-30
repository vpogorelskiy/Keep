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
        .package(path: "../../../../shared/Packages/Core/CoreDomain"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Features/AccountsApi"),
        .package(path: "../../../../shared/Packages/Features/CurrenciesApi"),
        .package(path: "../../../../shared/Packages/Support/TestSupport"),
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
