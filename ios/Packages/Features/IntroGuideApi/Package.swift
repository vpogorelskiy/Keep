// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IntroGuideApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "IntroGuideApi", targets: ["IntroGuideApi"])
    ],
    targets: [
        .target(name: "IntroGuideApi")
    ],
    swiftLanguageModes: [.v5]
)
