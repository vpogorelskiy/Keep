// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Accounts",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Accounts",
            targets: ["Accounts"]
        ),
    ],
    dependencies: [
        .package(path: "../../Core/CombineCompat"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/Icons"),
        .package(path: "../IconPickerApi"),
        .package(path: "../../Services/StorageApi"),
        .package(path: "../AccountsApi"),
        .package(path: "../CurrenciesApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Support/TestSupport"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Accounts",
            dependencies: [
                "CombineCompat",
                .product(name: "AccountsApi", package: "AccountsApi"),
                "CurrenciesApi",
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Assets",
                "Icons",
                .product(name: "IconPickerApi", package: "IconPickerApi"),
                "StorageApi",
                "Analytics",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "AccountsTests",
            dependencies: ["Accounts", "Analytics", "CoreUtilities", "CurrenciesApi", "Icons", "TestSupport"]
        )
    ],
    swiftLanguageModes: [.v5]
)
