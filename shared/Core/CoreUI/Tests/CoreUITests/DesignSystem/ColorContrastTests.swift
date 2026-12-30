@testable import CoreUI
import UIKit
import XCTest

/// Contrast requirements from `design/DESIGN_TOKENS.md`, checked in both appearances.
/// `text.tertiary` (placeholders, chevrons) and the pastel chart colors are below 3:1 by design;
/// the chart always shows percentages, so they're exempt.
final class ColorContrastTests: XCTestCase {
    func testTextAndMoneyColorsMeetBodyContrastOnEverySurface() {
        let foregrounds: [ColorToken] = [.textPrimary, .textSecondary, .moneyIncome, .moneyNegative, .moneyWarning, .accent]
        let backgrounds: [ColorToken] = [.bgGrouped, .bgSurface, .bgSheet, .bgSurfaceRaised]

        for style in Constants.styles {
            for foreground in foregrounds {
                for background in backgrounds {
                    let ratio = ColorContrast.ratio(of: foreground, on: background, style: style)
                    XCTAssertGreaterThanOrEqual(
                        ratio,
                        Constants.bodyMinimum,
                        "\(foreground.rawValue) on \(background.rawValue) in \(style == .dark ? "Dark" : "Light"): \(ratio)"
                    )
                }
            }
        }
    }

    func testOnAccentIsReadableOnAccent() {
        for style in Constants.styles {
            XCTAssertGreaterThanOrEqual(ColorContrast.ratio(of: .onAccent, on: .accent, style: style), Constants.bodyMinimum)
        }
    }

    func testRatioMatchesKnownValues() {
        let black = UIColor.black
        let white = UIColor.white
        XCTAssertEqual(ColorContrast.ratio(of: black, on: white, style: .light), 21, accuracy: 0.01)
        XCTAssertEqual(ColorContrast.ratio(of: white, on: white, style: .light), 1, accuracy: 0.01)
        // A fully transparent foreground is just the background.
        XCTAssertEqual(ColorContrast.ratio(of: black.withAlphaComponent(0), on: white, style: .light), 1, accuracy: 0.01)
    }

    private enum Constants {
        static let styles: [UIUserInterfaceStyle] = [.light, .dark]
        static let bodyMinimum = 4.5
    }
}
