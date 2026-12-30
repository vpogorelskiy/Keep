@testable import CoreUI
import Assets
import UIKit
import XCTest

final class ColorTokenTests: XCTestCase {
    func testEveryTokenHasAColorset() {
        for token in ColorToken.allCases {
            XCTAssertNotNil(
                UIColor(named: token.rawValue, in: AssetsBundle.bundle, compatibleWith: nil),
                "Missing colorset \(token.rawValue); run DesignTokens/generate_colorsets.py"
            )
        }
    }

    func testTokensMatchThePenpotExport() throws {
        // Xcode Cloud runs tests on a machine without the source checkout (ADR 0054); locally the file is there.
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: Self.tokensURL.path),
            "design/tokens.json isn't on this machine (no source checkout)"
        )
        let data = try Data(contentsOf: Self.tokensURL)
        let sets = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: [String: Any]])
        let names = Set(Constants.exportedSets.flatMap { sets[$0]?.keys.map { $0 } ?? [] })

        let exported = Set(
            names
                .filter { $0.hasPrefix(Constants.lightPrefix) }
                .map { String($0.dropFirst(Constants.lightPrefix.count)) }
                .filter { names.contains(Constants.darkPrefix + $0) }
                .filter { !Self.isMockupOnly($0) }
                .map { $0.replacingOccurrences(of: ".", with: "-") }
        )

        XCTAssertEqual(Set(ColorToken.allCases.map(\.rawValue)), exported)
    }

    func testChartFallsBackToOtherPastTheLastHue() {
        XCTAssertEqual(AppColors.Chart.count, 8)
        XCTAssertEqual(AppColors.Chart.color(at: AppColors.Chart.count), AppColors.Chart.other)
        XCTAssertEqual(AppColors.Chart.color(at: -1), AppColors.Chart.other)
    }

    // MARK: - Helpers

    /// `design/tokens.json` at the repository root, found from this file's location.
    private static var tokensURL: URL {
        var url = URL(fileURLWithPath: #filePath)
        // DesignSystem → CoreUITests → Tests → CoreUI → Core → Packages → shared → repo root
        for _ in 0..<8 { url.deleteLastPathComponent() }
        return url.appendingPathComponent("design/tokens.json")
    }

    private static func isMockupOnly(_ name: String) -> Bool {
        name == "bg.scrim" || name.hasPrefix("glass.") || name == "tabbar.material" || name == "tabbar.highlight"
    }

    private enum Constants {
        static let exportedSets = ["semantic/color", "semantic/chart-pastel"]
        static let lightPrefix = "light."
        static let darkPrefix = "dark."
    }
}
