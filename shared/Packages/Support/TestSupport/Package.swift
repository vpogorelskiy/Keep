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

// Android build (Skip, ADR 0076): XCTest there is a library the test runner links, not a framework.
if Context.environment["KEEP_ANDROID"] == "1" {
    for target in package.targets where target.name == "TestSupport" {
        target.linkerSettings = nil
    }
}
