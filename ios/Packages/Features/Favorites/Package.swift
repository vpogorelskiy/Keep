// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Favorites",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Favorites",
            targets: ["Favorites"]
        ),
    ],
    dependencies: [
        .package(path: "../../Core/CombineCompat"),
        .package(path: "../../Support/TestSupport"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Icons"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Services/StorageApi"),
        .package(path: "../AccountsApi"),
        .package(path: "../CategoriesApi"),
        .package(path: "../FavoritesApi"),
        .package(path: "../TagsApi"),
        .package(path: "../TransactionsApi"),
        .package(path: "../../Core/Analytics"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "Favorites",
            dependencies: [
                "CombineCompat",
                .product(name: "FavoritesApi", package: "FavoritesApi"),
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Icons",
                "Assets",
                "StorageApi",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "TagsApi", package: "TagsApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                "Analytics",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "FavoritesTests",
            dependencies: [
                "Favorites",
                "CombineCompat",
                "Analytics",
                "Assets",
                "CoreUI",
                "CoreUtilities",
                "Icons",
                "TestSupport",
                .product(name: "FavoritesApi", package: "FavoritesApi")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
