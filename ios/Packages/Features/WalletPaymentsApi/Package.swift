// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WalletPaymentsApi",
    defaultLocalization: "en",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "WalletPaymentsApi", targets: ["WalletPaymentsApi"])
    ],
    dependencies: [
        .package(path: "../../Core/CoreDomain"),
        .package(path: "../../Core/CoreUI")
    ],
    targets: [
        .target(
            name: "WalletPaymentsApi",
            dependencies: ["CoreDomain", "CoreUI"]
        )
    ],
    swiftLanguageModes: [.v5]
)
