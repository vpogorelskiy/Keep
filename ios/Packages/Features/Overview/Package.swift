// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Overview",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "Overview",
            targets: ["Overview"]
        ),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Assets"),
        .package(path: "../AccountsApi"),
        .package(path: "../CategoriesApi"),
        .package(path: "../CurrenciesApi"),
        .package(path: "../OverviewApi"),
        .package(path: "../TransactionsApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Support/TestSupport")
    ],
    targets: [
        .target(
            name: "Overview",
            dependencies: [
                .product(name: "OverviewApi", package: "OverviewApi"),
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "Assets",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                "Analytics"
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "OverviewTests",
            dependencies: [
                "Overview",
                .product(name: "OverviewApi", package: "OverviewApi"),
                "Assets",
                "CoreDomain",
                "CoreUtilities",
                .product(name: "AccountsApi", package: "AccountsApi"),
                .product(name: "CategoriesApi", package: "CategoriesApi"),
                .product(name: "CurrenciesApi", package: "CurrenciesApi"),
                .product(name: "TransactionsApi", package: "TransactionsApi"),
                "TestSupport"
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    package.dependencies += [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0")
    ]
    for target in package.targets where target.name == "Overview" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "SkipFuseUI", package: "skip-fuse-ui")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
