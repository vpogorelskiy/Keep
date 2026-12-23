// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SharedAccess",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "SharedAccess",
            targets: ["SharedAccess"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/CombineCompat"),
        .package(path: "../SharedAccessApi"),
        .package(path: "../SettingsApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport"),
        .package(path: "../../Services/StorageApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "SharedAccess",
            dependencies: [
                "CombineCompat",
                .product(name: "SharedAccessApi", package: "SharedAccessApi"),
                .product(name: "SettingsApi", package: "SettingsApi"),
                "Analytics",
                "Assets",
                "CoreDomain",
                "CoreUI",
                "CoreUtilities",
                "StorageApi",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "SharedAccessTests",
            dependencies: [
                "SharedAccess",
                .product(name: "SharedAccessApi", package: "SharedAccessApi"),
                .product(name: "SettingsApi", package: "SettingsApi"),
                "Analytics",
                "CoreDomain",
                "StorageApi",
                "TestSupport"
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
