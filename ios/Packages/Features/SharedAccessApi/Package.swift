// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SharedAccessApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "SharedAccessApi", targets: ["SharedAccessApi"])
    ],
    dependencies: [
        .package(path: "../../Services/StorageApi")
    ],
    targets: [
        .target(
            name: "SharedAccessApi",
            dependencies: ["StorageApi"]
        )
    ],
    swiftLanguageModes: [.v5]
)
