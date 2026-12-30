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
        .package(path: "../../../../shared/Packages/Services/AutomergeStoreApi"),
        .package(path: "../../../../shared/Packages/Services/StorageApi"),
        .package(path: "../../../../shared/Packages/Core/CoreUtilities"),
        .package(path: "../../../../shared/Packages/Support/TestSupport")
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
