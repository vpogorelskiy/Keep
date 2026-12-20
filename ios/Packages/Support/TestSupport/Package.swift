// swift-tools-version: 6.0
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
    ],
    swiftLanguageModes: [.v5]
)
