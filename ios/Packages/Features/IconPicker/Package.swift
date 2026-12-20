// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IconPicker",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "IconPicker",
            targets: ["IconPicker"]
        )
    ],
    dependencies: [
        .package(path: "../../Core/Assets"),
        .package(path: "../../Core/CoreUI"),
        .package(path: "../../Core/Icons"),
        .package(path: "../IconPickerApi"),
        .package(url: "https://github.com/hmlongco/Factory", from: "3.7.1")
    ],
    targets: [
        .target(
            name: "IconPicker",
            dependencies: [
                .product(name: "IconPickerApi", package: "IconPickerApi"),
                "Assets",
                "CoreUI",
                "Icons",
                .product(name: "FactoryKit", package: "Factory")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "IconPickerTests",
            dependencies: ["IconPicker", "Icons"]
        )
    ],
    swiftLanguageModes: [.v5]
)
