// swift-tools-version: 5.9
import PackageDescription

/// Helpers shared by the packages' unit test targets. Never a dependency of a non-test target.
let package = Package(
    name: "TestSupport",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "TestSupport",
            targets: ["TestSupport"]
        )
    ],
    targets: [
        .target(
            name: "TestSupport",
            linkerSettings: [.linkedFramework("XCTest")]
        )
    ]
)
