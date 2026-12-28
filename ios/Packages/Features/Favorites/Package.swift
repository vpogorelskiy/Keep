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

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
// Android builds Home's section and the Favorites screen: the form, the views factory and what only they need stay out.
// TODO(KEEP-202): build the form too.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    let shared = [
        "Core/Analytics", "Core/Assets", "Core/CoreDomain", "Core/CoreUI", "Core/CoreUtilities", "Core/Icons",
        "Features/AccountsApi", "Features/CategoriesApi", "Features/FavoritesApi", "Services/StorageApi"
    ]
    package.dependencies = shared.map { .package(path: "../../\($0)") } + [
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1"),
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0")
    ]
    package.targets = [
        .target(
            name: "Favorites",
            dependencies: shared.map { $0.split(separator: "/") }.map { parts in
                .product(name: String(parts[1]), package: String(parts[1]))
            } + [
                .product(name: "FactoryKit", package: "Factory"),
                .product(name: "SkipFuse", package: "skip-fuse"),
                .product(name: "SkipFuseUI", package: "skip-fuse-ui")
            ],
            exclude: [
                "Presentation/FavoritesViewsFactoryImpl.swift",
                "Presentation/ViewModels/AddFavoriteViewModel.swift",
                "Presentation/Views/AddFavoriteScreen.swift"
            ],
            resources: [.process("Resources")],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        )
    ]
}
