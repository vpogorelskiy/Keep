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
        .package(path: "../IconPickerApi")
    ],
    targets: [
        .target(
            name: "IconPicker",
            dependencies: [
                .product(name: "IconPickerApi", package: "IconPickerApi"),
                "Assets",
                "CoreUI",
                "Icons"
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
