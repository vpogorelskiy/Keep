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
        .package(path: "../../../../shared/Core/Analytics"),
        .package(path: "../../../../shared/Core/Assets"),
        .package(path: "../../../../shared/Core/CoreDomain"),
        .package(path: "../../../../shared/Core/CoreUI"),
        .package(path: "../../../../shared/Core/CoreUtilities"),
        .package(path: "../../../../shared/Core/Icons"),
        .package(path: "../../../../shared/Support/TestSupport"),
        .package(path: "../../../../shared/Features/AboutApi"),
        .package(path: "../../../../shared/Services/ActionAnalytics"),
        .package(path: "../../../../shared/Features/AccountsApi"),
        .package(path: "../../../../shared/Features/BudgetsApi"),
        .package(path: "../../../../shared/Features/CategoriesApi"),
        .package(path: "../../../../shared/Features/CurrenciesApi"),
        .package(path: "../../../../shared/Features/ExportApi"),
        .package(path: "../../../../shared/Features/FavoritesApi"),
        .package(path: "../../../../shared/Features/HelpApi"),
        .package(path: "../../../../shared/Features/IconPickerApi"),
        .package(path: "../../../../shared/Features/IntroGuideApi"),
        .package(path: "../../../../shared/Features/OverviewApi"),
        .package(path: "../../../../shared/Features/RecurringApi"),
        .package(path: "../../../../shared/Features/SettingsApi"),
        .package(path: "../../../../shared/Features/SharedAccessApi"),
        .package(path: "../../../../shared/Features/TagsApi"),
        .package(path: "../../../../shared/Features/TransactionsApi"),
        .package(path: "../../../../shared/Features/VoiceInputApi"),
        .package(path: "../../../../shared/Features/WalletPaymentsApi"),
        .package(path: "../../Services/Monetization"),
        .package(path: "../../../../shared/Services/MonetizationApi"),
        .package(path: "../../../../shared/Services/StorageApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "AppUI",
            dependencies: [
                "AboutApi",
                "AccountsApi",
                "ActionAnalytics",
                "Analytics",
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
                "MonetizationApi",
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
                "CategoriesApi",
                "CoreDomain",
                "CoreUI",
                "FavoritesApi",
                "IconPickerApi",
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
