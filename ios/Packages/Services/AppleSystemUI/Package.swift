// swift-tools-version: 6.0
import PackageDescription

/// The iOS side of CoreUI's `PlatformPresenters` (ADR 0082): the UIKit share sheet, document pickers, document browser
/// and anchored popover. Only Integration imports it.
let package = Package(
    name: "AppleSystemUI",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "AppleSystemUI",
            targets: ["AppleSystemUI"]
        )
    ],
    dependencies: [
        .package(path: "../../../../shared/Packages/Core/CoreUI")
    ],
    targets: [
        .target(
            name: "AppleSystemUI",
            dependencies: ["CoreUI"]
        )
    ],
    swiftLanguageModes: [.v5]
)
