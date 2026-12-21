import SwiftUI

/// How an amount is presented. Expenses are never red: red is reserved for real problems.
public enum MoneyKind: Equatable, Sendable {
    /// "−" sign, primary text color.
    case expense
    /// "+" sign, income green.
    case income
    /// No sign, secondary color: money moving between own accounts.
    case transfer
    /// An account balance or total: no sign when positive, "−" and the negative color below zero.
    case balance(isNegative: Bool)
}

/// Sign and color rules for amounts, kept separate from the views so they can be unit tested.
public enum MoneyFormatting {
    /// U+2212 MINUS SIGN, which lines up with "+" and digits better than a hyphen.
    public static let minusSign = "\u{2212}"
    public static let plusSign = "+"

    /// Adds the sign for `kind` to an already formatted, unsigned amount ("$4.50").
    public static func signedText(_ formattedMagnitude: String, kind: MoneyKind) -> String {
        switch kind {
        case .expense: minusSign + formattedMagnitude
        case .income: plusSign + formattedMagnitude
        case .transfer: formattedMagnitude
        case .balance(let isNegative): isNegative ? minusSign + formattedMagnitude : formattedMagnitude
        }
    }

    /// The token-backed color for `kind`.
    public static func color(for kind: MoneyKind) -> Color {
        switch kind {
        case .expense: AppColors.Money.expense
        case .income: AppColors.Money.income
        case .transfer: AppColors.Money.transfer
        case .balance(let isNegative): isNegative ? AppColors.Money.negative : AppColors.Text.primary
        }
    }
}

/// An amount with the sign, color and tabular digits for its kind.
public struct AmountText: View {
    public enum Style {
        /// 17 semibold, list rows.
        case row
        /// 22 semibold, donut center.
        case title2
        /// 28 semibold, summary cards.
        case title
        /// 40 semibold, the hero amount in sheets.
        case hero
    }

    private let formattedMagnitude: String
    private let kind: MoneyKind
    private let style: Style

    /// - Parameter formattedMagnitude: the amount already formatted with its currency and without a
    ///   sign, e.g. "$4.50" or "92.10 EUR".
    public init(_ formattedMagnitude: String, kind: MoneyKind, style: Style = .row) {
        self.formattedMagnitude = formattedMagnitude
        self.kind = kind
        self.style = style
    }

    public var body: some View {
        styled(Text(MoneyFormatting.signedText(formattedMagnitude, kind: kind)))
            .foregroundStyle(MoneyFormatting.color(for: kind))
            .lineLimit(1)
            .minimumScaleFactor(Constants.minimumScale)
    }

    @ViewBuilder
    private func styled(_ text: Text) -> some View {
        switch style {
        case .row: text.font(AppFonts.amountRow)
        case .title2: text.font(AppFonts.amountTitle2)
        case .title: text.font(AppFonts.amountTitle)
        case .hero: text.amountHeroFont()
        }
    }

    private enum Constants {
        static let minimumScale: CGFloat = 0.6
    }
}

#if !os(Android)
#Preview {
    VStack(alignment: .trailing, spacing: Spacing.xs) {
        AmountText("$4.50", kind: .expense)
        AmountText("$2,500.00", kind: .income)
        AmountText("$100.00", kind: .transfer)
        AmountText("$450.20", kind: .balance(isNegative: true))
        AmountText("$1,840.25", kind: .balance(isNegative: false), style: .title)
        AmountText("25.00", kind: .balance(isNegative: false), style: .hero)
    }
    .padding()
}
#endif
