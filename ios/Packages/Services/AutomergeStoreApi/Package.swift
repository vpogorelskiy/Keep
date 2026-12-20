// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AutomergeStoreApi",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "AutomergeStoreApi", targets: ["AutomergeStoreApi"]),
    ],
    dependencies: [
        .package(path: "../StorageApi")
    ],
    targets: [
        .target(
            name: "AutomergeStoreApi",
            dependencies: ["StorageApi"]
        ),
    ],
    swiftLanguageModes: [.v5]
)
