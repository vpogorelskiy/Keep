// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ActionAnalytics",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "ActionAnalytics",
            targets: ["ActionAnalytics"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Features/AccountsApi"),
        .package(path: "../../Features/BudgetsApi"),
        .package(path: "../../Features/FavoritesApi"),
        .package(path: "../../Features/OverviewApi"),
        .package(path: "../../Features/RecurringApi"),
        .package(path: "../../Features/TransactionsApi"),
        .package(path: "../../Features/WalletPaymentsApi")
    ],
    targets: [
        .target(
            name: "ActionAnalytics",
            dependencies: [
                "AccountsApi",
                "Analytics",
                "BudgetsApi",
                "CoreUI",
                "FavoritesApi",
                "OverviewApi",
                "RecurringApi",
                "TransactionsApi",
                "WalletPaymentsApi"
            ]
        ),
        .testTarget(
            name: "ActionAnalyticsTests",
            dependencies: [
                "ActionAnalytics",
                "AccountsApi",
                "Analytics",
                "BudgetsApi",
                "CoreUI",
                "FavoritesApi",
                "OverviewApi",
                "RecurringApi",
                "TransactionsApi",
                "WalletPaymentsApi"
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
// SkipFuseUI comes through CoreUI. Declaring it here too makes Skip rename the `SwiftUI` module, and the tests' build
// fails at random with "no such module 'SwiftUI'" in a dependency.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    package.dependencies += [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0")
    ]
    for target in package.targets where target.name == "ActionAnalytics" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
}
