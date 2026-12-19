// swift-tools-version: 5.9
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
    ]
)
