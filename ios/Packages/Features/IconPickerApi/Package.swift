// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IconPickerApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "IconPickerApi", targets: ["IconPickerApi"])
    ],
    dependencies: [
        .package(path: "../../Core/Icons")
    ],
    targets: [
        .target(
            name: "IconPickerApi",
            dependencies: ["Icons"]
        )
    ],
    swiftLanguageModes: [.v5]
)
