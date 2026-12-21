import SwiftUI

/// App typography system.
public enum AppFonts {
    // MARK: - Titles
    public static let largeTitle = Font.largeTitle.weight(.bold)
    public static let title = Font.title.weight(.semibold)
    public static let title2 = Font.title2.weight(.semibold)
    public static let title3 = Font.title3.weight(.medium)

    // MARK: - Headlines
    public static let headline = Font.headline
    public static let subheadline = Font.subheadline

    // MARK: - Body
    public static let body = Font.body
    public static let bodyBold = Font.body.weight(.semibold)
    public static let callout = Font.callout
    public static let caption = Font.caption
    public static let caption2 = Font.caption2

    // MARK: - Custom Sizes
    public static func custom(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }
}

// MARK: - Calm Native text styles

/// Text styles from the Penpot `type.*` tokens (see `design/DESIGN_TOKENS.md`). All of them are
/// built on Dynamic Type text styles, so they scale with the user's text size.
public extension AppFonts {
    // MARK: - Amounts (always tabular digits)

    /// `type.amount-title`: SF Pro Display 600 28.
    static let amountTitle = Font.title.weight(.semibold).tabularDigits
    /// `type.amount-title2`: SF Pro Display 600 22 (donut center).
    static let amountTitle2 = Font.title2.weight(.semibold).tabularDigits
    /// `type.amount-row`: SF Pro Text 600 17.
    static let amountRow = Font.body.weight(.semibold).tabularDigits

    // MARK: - Titles

    /// `type.title1`: 400 28.
    static let title1 = Font.title
    /// `type.title1-emphasized`: 700 28 (sheet hero titles).
    static let title1Emphasized = Font.title.bold()
    /// `type.title2`: 400 22, used for keypad digits.
    static let keypadDigit = Font.title2

    // MARK: - Text

    /// `type.body-emphasized`: 700 17.
    static let bodyEmphasized = Font.body.bold()
    /// `type.subheadline-emphasized`: 600 15.
    static let subheadlineEmphasized = Font.subheadline.weight(.semibold)
    /// `type.control`: 500 15, chip and segment labels.
    static let control = Font.subheadline.weight(.medium)
    /// `type.control-small`: 500 13.
    static let controlSmall = Font.footnote.weight(.medium)
    /// `type.footnote`: 400 13.
    static let footnote = Font.footnote
    /// `type.footnote-emphasized`: 600 13, section headers.
    static let footnoteEmphasized = Font.footnote.weight(.semibold)
    /// `type.caption-emphasized`: 600 12.
    static let captionEmphasized = Font.caption.weight(.semibold)
}

// MARK: - Hero amount

public extension View {
    /// `type.amount-hero`: SF Pro Display 600 40 with tabular digits, scaled relative to Large Title.
    ///
    /// There's no 40pt system text style, so the size is scaled with `@ScaledMetric`.
    func amountHeroFont() -> some View {
        modifier(AmountHeroFontModifier())
    }
}

struct AmountHeroFontModifier: ViewModifier {
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = Constants.heroSize

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: .semibold).tabularDigits)
    }

    private enum Constants {
        static let heroSize: CGFloat = 40
    }
}

// MARK: - Scaled fixed size

public extension View {
    /// A system font of a design-given point size that still follows Dynamic Type: `size` at the default
    /// text size, scaled like `textStyle` otherwise. Use it for SF Symbols drawn at a fixed size; text uses an
    /// `AppFonts` style. At the default text size it renders exactly like `.font(.system(size:weight:))`.
    func scaledFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        relativeTo textStyle: Font.TextStyle = .body
    ) -> some View {
        modifier(ScaledFontModifier(
            size: size,
            weight: weight,
            textStyle: textStyle
        ))
    }
}

struct ScaledFontModifier: ViewModifier {
    init(
        size: CGFloat,
        weight: Font.Weight,
        textStyle: Font.TextStyle
    ) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: textStyle)
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight))
    }

    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
}

// MARK: - Tabular Digits

private extension Font {
    /// Tabular digits, which SkipUI's `Font` doesn't offer: amounts keep proportional digits on Android.
    var tabularDigits: Font {
        #if os(Android)
        self
        #else
        monospacedDigit()
        #endif
    }
}
