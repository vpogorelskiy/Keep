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

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
// Android builds the use cases and Home's Balance card: the accounts screens and what only they need stay out.
// TODO(KEEP-146): build the screens too.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    let shared = [
        "Core/Analytics", "Core/Assets", "Core/CoreDomain", "Core/CoreUI", "Core/CoreUtilities",
        "Features/AccountsApi", "Features/CurrenciesApi", "Services/StorageApi"
    ]
    package.dependencies = shared.map { .package(path: "../../\($0)") } + [
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1"),
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0"),
        .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.0.0")
    ]
    package.targets = [
        .target(
            name: "Accounts",
            dependencies: shared.map { $0.split(separator: "/") }.map { parts in
                .product(name: String(parts[1]), package: String(parts[1]))
            } + [
                .product(name: "FactoryKit", package: "Factory"),
                .product(name: "SkipFuse", package: "skip-fuse"),
                .product(name: "SkipFuseUI", package: "skip-fuse-ui")
            ],
            exclude: [
                "Presentation/AccountsViewsFactoryImpl.swift",
                "Presentation/ViewModels/AddAccountViewModel.swift",
                "Presentation/Views/AccountRow.swift",
                "Presentation/Views/AccountTypePickerScreen.swift",
                "Presentation/Views/AccountsScreen.swift",
                "Presentation/Views/AddAccountScreen.swift"
            ],
            resources: [.process("Resources")],
            plugins: [.plugin(name: "skipstone", package: "skip")]
        )
    ]
}
