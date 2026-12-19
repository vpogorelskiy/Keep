import Assets
import CoreUI
import CurrenciesApi
import SwiftUI

/// A currency in a list: symbol badge, name, subtitle and an optional accessory.
struct CurrencyRow: View {
    enum Accessory {
        case none
        case checkmark
        case chevron
    }

    // MARK: - Constructors

    init(
        currency: Currency,
        subtitle: String,
        accessory: Accessory,
        showsPinGlyph: Bool
    ) {
        self.currency = currency
        self.subtitle = subtitle
        self.accessory = accessory
        self.showsPinGlyph = showsPinGlyph
    }

    // MARK: - UI Structure

    var body: some View {
        HStack(spacing: Spacing.sm) {
            CurrencyBadge(symbol: currency.symbol, diameter: Size.iconContainer)
            VStack(alignment: .leading, spacing: Constants.textSpacing) {
                Text(currency.localizedName)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Spacing.xs)
            if showsPinGlyph {
                Image(systemName: Icons.Currencies.pinnedGlyph)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .accessibilityHidden(true)
            }
            accessoryView
        }
        .frame(minHeight: Size.row)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var accessoryView: some View {
        switch accessory {
        case .none:
            EmptyView()
        case .checkmark:
            Image(systemName: Icons.Currencies.selected)
                .font(AppFonts.bodyBold)
                .foregroundStyle(AppColors.accent)
                .accessibilityHidden(true)
        case .chevron:
            Image(systemName: Icons.DesignSystem.chevronRight)
                .font(AppFonts.footnoteEmphasized)
                .foregroundStyle(AppColors.Text.tertiary)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Private Variables

    private let currency: Currency
    private let subtitle: String
    private let accessory: Accessory
    private let showsPinGlyph: Bool

    // MARK: - Constants

    private enum Constants {
        static let textSpacing: CGFloat = 2
    }
}

/// The currency symbol in a tinted circle; long symbols ("DIN", "CHF") get a smaller font.
struct CurrencyBadge: View {
    // MARK: - Constructors

    init(
        symbol: String,
        diameter: CGFloat
    ) {
        self.symbol = symbol.filter { !$0.isWhitespace && $0 != Constants.leftToRightMark }
        self.diameter = diameter
    }

    // MARK: - UI Structure

    var body: some View {
        Text(symbol)
            .font(font)
            .foregroundStyle(AppColors.accent)
            .lineLimit(1)
            .minimumScaleFactor(Constants.minimumScale)
            .padding(.horizontal, diameter * Constants.horizontalInsetRatio)
            .frame(width: diameter, height: diameter)
            .background(AppColors.accentSoft, in: Circle())
            .accessibilityHidden(true)
    }

    // MARK: - Private Variables

    private let symbol: String
    private let diameter: CGFloat

    private var font: Font {
        let isLarge = diameter > Size.iconContainer
        switch symbol.count {
        case ...1: return isLarge ? AppFonts.title : AppFonts.bodyBold
        case 2: return isLarge ? AppFonts.title2 : AppFonts.subheadlineEmphasized
        default: return isLarge ? AppFonts.title3 : AppFonts.captionEmphasized
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let leftToRightMark: Character = "\u{200E}"
        static let minimumScale: CGFloat = 0.5
        static let horizontalInsetRatio: CGFloat = 0.12
    }
}

/// Uppercase footnote header above a list section, matching `SectionHeader` in Settings.
struct CurrencySectionHeader: View {
    // MARK: - Constructors

    init(_ title: String) {
        self.title = title
    }

    // MARK: - UI Structure

    var body: some View {
        Text(title)
            .textCase(.uppercase)
            .font(AppFonts.footnoteEmphasized)
            .foregroundStyle(AppColors.Text.secondary)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Private Variables

    private let title: String
}
