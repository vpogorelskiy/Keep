// swift-tools-version: 6.0
import PackageDescription

// The space files of the Apple platforms (sandbox, iCloud Drive, Files) behind `SpaceFileProvider`.
// Moves bytes only: it must not depend on Automerge or AutomergeStore (ADR 0073).
let package = Package(
    name: "AppleFileStorage",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "AppleFileStorage",
            targets: ["AppleFileStorage"]
        )
    ],
    dependencies: [
        .package(path: "../AutomergeStoreApi"),
        .package(path: "../StorageApi"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport")
    ],
    targets: [
        .target(
            name: "AppleFileStorage",
            dependencies: [
                "AutomergeStoreApi",
                "StorageApi",
                "CoreUtilities"
            ]
        ),
        .testTarget(
            name: "AppleFileStorageTests",
            dependencies: [
                "AppleFileStorage",
                "AutomergeStoreApi",
                "StorageApi",
                "CoreUtilities",
                "TestSupport"
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
