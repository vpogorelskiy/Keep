#if canImport(UIKit)
import UIKit

/// WCAG 2 contrast ratios between design tokens, resolved for a given appearance.
///
/// Used by the design system gallery and the token tests.
public enum ColorContrast {
    /// The contrast ratio (1...21) of `foreground` drawn on `background` in `style`.
    ///
    /// A translucent foreground is composited over the background first.
    public static func ratio(
        of foreground: UIColor,
        on background: UIColor,
        style: UIUserInterfaceStyle
    ) -> Double {
        let traits = UITraitCollection(userInterfaceStyle: style)
        let back = components(of: background.resolvedColor(with: traits))
        let front = composite(components(of: foreground.resolvedColor(with: traits)), over: back)
        let lighter = max(luminance(front), luminance(back))
        let darker = min(luminance(front), luminance(back))
        return (lighter + Constants.flare) / (darker + Constants.flare)
    }

    /// Token convenience: `ratio(of: .textSecondary, on: .bgSurface, style: .dark)`.
    public static func ratio(of foreground: ColorToken, on background: ColorToken, style: UIUserInterfaceStyle) -> Double {
        ratio(of: foreground.uiColor, on: background.uiColor, style: style)
    }

    private typealias RGBA = (red: Double, green: Double, blue: Double, alpha: Double)

    private static func components(of color: UIColor) -> RGBA {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        let converted = color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        assert(converted, "\(color) has no RGB representation")
        return (Double(red), Double(green), Double(blue), Double(alpha))
    }

    private static func composite(_ front: RGBA, over back: RGBA) -> RGBA {
        let alpha = front.alpha
        return (
            front.red * alpha + back.red * (1 - alpha),
            front.green * alpha + back.green * (1 - alpha),
            front.blue * alpha + back.blue * (1 - alpha),
            1
        )
    }

    private static func luminance(_ color: RGBA) -> Double {
        func linear(_ channel: Double) -> Double {
            channel <= Constants.linearThreshold
                ? channel / Constants.linearDivisor
                : pow((channel + Constants.gammaOffset) / Constants.gammaDivisor, Constants.gamma)
        }
        return Constants.redWeight * linear(color.red)
            + Constants.greenWeight * linear(color.green)
            + Constants.blueWeight * linear(color.blue)
    }

    private enum Constants {
        static let flare = 0.05
        static let linearThreshold = 0.03928
        static let linearDivisor = 12.92
        static let gammaOffset = 0.055
        static let gammaDivisor = 1.055
        static let gamma = 2.4
        static let redWeight = 0.2126
        static let greenWeight = 0.7152
        static let blueWeight = 0.0722
    }
}
#endif
