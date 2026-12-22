@testable import Assets
import UIKit
import XCTest

final class GlyphsTests: XCTestCase {
    /// Constants that stay SF Symbols or Keep's own custom symbol on purpose (ADR 0051).
    private static let nonGlyphIcons: Set<String> = [
        "faceid", "touchid", "opticid", "square.2.layers.3d.fill", "custom.arrow.split"
    ]

    func testEveryGlyphConstantResolvesToAnAsset() throws {
        let names = try Self.iconConstants().filter(GlyphNames.isGlyph)

        XCTAssertGreaterThan(names.count, 100)
        for name in Set(names) {
            XCTAssertNotNil(UIImage(icon: name), "No asset for \(name)")
        }
    }

    func testOnlyDocumentedConstantsAreNotGlyphs() throws {
        let others = try Self.iconConstants().filter { !GlyphNames.isGlyph($0) }

        XCTAssertEqual(Set(others).subtracting(Self.nonGlyphIcons), [])
    }

    func testBoldWeightUsesTheBoldDrawingWhenTheGlyphHasOne() {
        XCTAssertEqual(GlyphNames.resolve("glyph.x", weight: .bold), "glyph.x.bold")
        XCTAssertEqual(GlyphNames.resolve("glyph.x", weight: .regular), "glyph.x")
    }

    func testBoldWeightFallsBackToRegularWithoutABoldDrawing() {
        XCTAssertEqual(GlyphNames.resolve("glyph.circle-dashed", weight: .bold), "glyph.circle-dashed")
    }

    func testBoldWeightKeepsFillDrawings() {
        XCTAssertEqual(GlyphNames.resolve("glyph.heart.fill", weight: .bold), "glyph.heart.fill")
    }

    func testBiometricGlyphsStaySystemSymbols() {
        XCTAssertNotNil(UIImage(icon: Icons.AppLock.faceID))
        XCTAssertFalse(GlyphNames.isGlyph(Icons.AppLock.faceID))
    }
}

// MARK: - Private Methods

private extension GlyphsTests {
    /// Every `static let name = "value"` in `Icons+*.swift` (array literals such as the category icon options
    /// hold catalogue ids and are skipped).
    static func iconConstants() throws -> [String] {
        var directory = URL(fileURLWithPath: #filePath)
        // AssetsTests → Tests → Assets
        for _ in 0..<3 { directory.deleteLastPathComponent() }
        directory.appendPathComponent("Sources/Assets/Icons")
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("Icons") && $0.pathExtension == "swift" }
        let pattern = try NSRegularExpression(pattern: #"static let `?\w+`?\s*=\s*"([^"]+)""#)
        return try files.flatMap { file -> [String] in
            let source = try String(contentsOf: file, encoding: .utf8)
            let range = NSRange(source.startIndex..., in: source)
            return pattern.matches(in: source, range: range).compactMap { match in
                Range(match.range(at: 1), in: source).map { String(source[$0]) }
            }
        }
    }
}
