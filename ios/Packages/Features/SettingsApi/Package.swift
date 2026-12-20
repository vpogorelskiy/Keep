// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SettingsApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "SettingsApi", targets: ["SettingsApi"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Services/AppLock")
    ],
    targets: [
        .target(
            name: "SettingsApi",
            dependencies: [
                .product(name: "CoreUI", package: "CoreUI"),
                .product(name: "CoreUtilities", package: "CoreUtilities"),
                .product(name: "AppLockApi", package: "AppLock")
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
