// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Categories",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Categories",
            targets: ["Categories"]
        ),
    ],
    dependencies: [
        .package(path: "../../Core/CombineCompat"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/Icons"),
        .package(path: "../../Support/TestSupport"),
        .package(path: "../../Services/StorageApi"),
        .package(path: "../CategoriesApi"),
        .package(path: "../IconPickerApi"),
        .package(path: "../../Core/Analytics"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Categories",
            dependencies: [
                "CombineCompat",
                .product(name: "CategoriesApi", package: "CategoriesApi"),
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
            name: "CategoriesTests",
            dependencies: ["Categories", "Icons", "TestSupport"]
        )
    ],
    swiftLanguageModes: [.v5]
)
