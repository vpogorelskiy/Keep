// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AutomergeStoreApi",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "AutomergeStoreApi", targets: ["AutomergeStoreApi"]),
    ],
    dependencies: [],
    targets: [
        .target(
            name: "AutomergeStoreApi",
            dependencies: []
        ),
    ]
)
