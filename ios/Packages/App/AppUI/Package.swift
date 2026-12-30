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
        .package(path: "../../../../shared/Packages/Core/Analytics"),
        .package(path: "../../../../shared/Packages/Core/Assets"),
        .package(path: "../../../../shared/Packages/Core/CoreDomain"),
        .package(path: "../../../../shared/Packages/Core/CoreUI"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Core/Icons"),
        .package(path: "../../../../shared/Packages/Support/TestSupport"),
        .package(path: "../../../../shared/Packages/Features/AboutApi"),
        .package(path: "../../../../shared/Packages/Features/AccountsApi"),
        .package(path: "../../../../shared/Packages/Features/BudgetsApi"),
        .package(path: "../../../../shared/Packages/Features/CategoriesApi"),
        .package(path: "../../../../shared/Packages/Features/CurrenciesApi"),
        .package(path: "../../../../shared/Packages/Features/ExportApi"),
        .package(path: "../../../../shared/Packages/Features/FavoritesApi"),
        .package(path: "../../../../shared/Packages/Features/HelpApi"),
        .package(path: "../../../../shared/Packages/Features/IconPickerApi"),
        .package(path: "../../../../shared/Packages/Features/IntroGuideApi"),
        .package(path: "../../../../shared/Packages/Features/OverviewApi"),
        .package(path: "../../../../shared/Packages/Features/RecurringApi"),
        .package(path: "../../../../shared/Packages/Features/SettingsApi"),
        .package(path: "../../../../shared/Packages/Features/SharedAccessApi"),
        .package(path: "../../../../shared/Packages/Features/TagsApi"),
        .package(path: "../../../../shared/Packages/Features/TransactionsApi"),
        .package(path: "../../../../shared/Packages/Features/VoiceInputApi"),
        .package(path: "../../../../shared/Packages/Features/WalletPaymentsApi"),
        .package(path: "../../Services/Monetization"),
        .package(path: "../../../../shared/Packages/Services/StorageApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "AppUI",
            dependencies: [
                "AboutApi",
                "AccountsApi",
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
