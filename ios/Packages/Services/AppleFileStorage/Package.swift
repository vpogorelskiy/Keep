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
        .package(path: "../../../../shared/Services/AutomergeStoreApi"),
        .package(path: "../../../../shared/Services/StorageApi"),
        .package(path: "../../../../shared/Core/CoreUtilities"),
        .package(path: "../../../../shared/Support/TestSupport")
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
