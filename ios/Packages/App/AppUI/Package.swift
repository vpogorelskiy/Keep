// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppUI",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "AppUI",
            targets: ["AppUI"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Core/Icons"),
        .package(path: "../../Support/TestSupport"),
        .package(path: "../../Features/AboutApi"),
        .package(path: "../../Features/AccountsApi"),
        .package(path: "../../Features/BudgetsApi"),
        .package(path: "../../Features/CategoriesApi"),
        .package(path: "../../Features/CurrenciesApi"),
        .package(path: "../../Features/ExportApi"),
        .package(path: "../../Features/FavoritesApi"),
        .package(path: "../../Features/HelpApi"),
        .package(path: "../../Features/IconPickerApi"),
        .package(path: "../../Features/IntroGuideApi"),
        .package(path: "../../Features/OverviewApi"),
        .package(path: "../../Features/RecurringApi"),
        .package(path: "../../Features/SettingsApi"),
        .package(path: "../../Features/SharedAccessApi"),
        .package(path: "../../Features/TagsApi"),
        .package(path: "../../Features/TransactionsApi"),
        .package(path: "../../Features/VoiceInputApi"),
        .package(path: "../../Features/WalletPaymentsApi"),
        .package(path: "../../Services/AppLock"),
        .package(path: "../../Services/Monetization"),
        .package(path: "../../Services/StorageApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "AppUI",
            dependencies: [
                "AboutApi",
                "AccountsApi",
                "Analytics",
                "AppLock",
                "Assets",
                "BudgetsApi",
                "CategoriesApi",
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "CurrenciesApi",
                "ExportApi",
                "FavoritesApi",
                "HelpApi",
                "IconPickerApi",
                "Icons",
                "IntroGuideApi",
                "Monetization",
                "OverviewApi",
                "RecurringApi",
                "SettingsApi",
                "SharedAccessApi",
                "StorageApi",
                "TagsApi",
                "TransactionsApi",
                "VoiceInputApi",
                "WalletPaymentsApi",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")],
            swiftSettings: [
                // Developer tools: Debug gets them here, Beta from Fastlane (ADR 0034).
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "AppUITests",
            dependencies: [
                "AppUI",
                "AccountsApi",
                "Analytics",
                "BudgetsApi",
                "CoreDomain",
                "CoreUI",
                "FavoritesApi",
                "IntroGuideApi",
                "OverviewApi",
                "RecurringApi",
                "SettingsApi",
                "SharedAccessApi",
                "StorageApi",
                "TestSupport",
                "TransactionsApi",
                .product(name: "FactoryKit", package: "Factory")
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
