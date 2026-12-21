// swift-tools-version: 6.0
import PackageDescription

// The Android build (KEEP_ANDROID, ADR 0076) uses GRDB from a patched copy that compiles its own SQLite: the NDK ships
// none. android/scripts/env.sh sets KEEP_GRDB_PATH to the machine-wide copy of android/scripts/prepare-grdb.sh (ADR 0078).
let grdb: Package.Dependency = Context.environment["KEEP_ANDROID"] == "1"
    ? .package(path: Context.environment["KEEP_GRDB_PATH"] ?? "KEEP_GRDB_PATH is not set, see android/scripts/env.sh")
    : .package(url: "https://github.com/groue/GRDB.swift", from: "7.12.0")

let package = Package(
    name: "SQLiteStore",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "SQLiteStore",
            targets: ["SQLiteStore"]
        )
    ],
    dependencies: [
        .package(path: "../StorageApi"),
        .package(path: "../../Core/Analytics"),
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUtilities"),
        .package(path: "../../Support/TestSupport"),
        grdb
    ],
    targets: [
        .target(
            name: "SQLiteStore",
            dependencies: [
                "Analytics",
                "CoreDomain",
                "CoreUtilities",
                "StorageApi",
                .product(name: "GRDB", package: "GRDB.swift")
            ],
            resources: [.process("Resources")],
            swiftSettings: [
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "SQLiteStoreTests",
            dependencies: [
                "SQLiteStore",
                "Analytics",
                "CoreDomain",
                "StorageApi",
                "TestSupport",
                .product(name: "GRDB", package: "GRDB.swift")
            ],
            swiftSettings: [
                .define("ALLOW_IAP_BYPASS", .when(configuration: .debug))
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)

// Android build (Skip, ADR 0076). Only the scripts in android/ set KEEP_ANDROID, so iOS resolves nothing from here.
if Context.environment["KEEP_ANDROID"] == "1" {
    package.platforms = [.iOS(.v17), .macOS(.v14)]
    package.dependencies += [
        .package(url: "https://github.com/skiptools/skip.git", from: "1.9.27"),
        .package(url: "https://github.com/skiptools/skip-fuse.git", from: "1.0.0"),
        .package(url: "https://github.com/OpenCombine/OpenCombine.git", from: "0.14.0"),
        .package(url: "https://github.com/apple/swift-crypto.git", "3.0.0"..<"5.0.0")
    ]
    for target in package.targets where target.name == "SQLiteStore" {
        target.dependencies += [
            .product(name: "SkipFuse", package: "skip-fuse"),
            .product(name: "OpenCombine", package: "OpenCombine"),
            .product(name: "OpenCombineDispatch", package: "OpenCombine"),
            .product(name: "Crypto", package: "swift-crypto")
        ]
        target.plugins = (target.plugins ?? []) + [.plugin(name: "skipstone", package: "skip")]
    }
    for target in package.targets where target.name == "SQLiteStoreTests" {
        target.dependencies += [.product(name: "OpenCombine", package: "OpenCombine")]
    }
}
