// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VoiceInputApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "VoiceInputApi", targets: ["VoiceInputApi"]),
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI"),
    ],
    targets: [
        .target(
            name: "VoiceInputApi",
            dependencies: [
                "CoreUI",
                "CoreDomain",
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
