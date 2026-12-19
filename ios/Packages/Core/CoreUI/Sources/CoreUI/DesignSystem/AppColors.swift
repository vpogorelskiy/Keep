import SwiftUI

/// The app's colors: semantic tokens backed by `ColorToken` colorsets. Names mirror `design/DESIGN_TOKENS.md`;
/// feature code takes every color from here (`scripts/check_raw_colors.py`).
public enum AppColors {}

// MARK: - Calm Native semantic colors

public extension AppColors {
    enum Background {
        public static let grouped = ColorToken.bgGrouped.color
        public static let surface = ColorToken.bgSurface.color
        public static let sheet = ColorToken.bgSheet.color
        /// Cards and chips inside sheets.
        public static let surfaceRaised = ColorToken.bgSurfaceRaised.color
        public static let iconContainer = ColorToken.bgIconContainer.color
        /// Translucent layer that dims the screen under a transient overlay (hold to talk).
        public static let dimming = ColorToken.bgDimming.color
    }

    enum Text {
        public static let primary = ColorToken.textPrimary.color
        public static let secondary = ColorToken.textSecondary.color
        /// Placeholders and chevrons only; below 4.5:1 by design.
        public static let tertiary = ColorToken.textTertiary.color
    }

    static let separator = ColorToken.separator.color
    static let accent = ColorToken.accent.color
    /// Selected chips and recognized tokens.
    static let accentSoft = ColorToken.accentSoft.color
    static let onAccent = ColorToken.onAccent.color

    enum Money {
        public static let income = ColorToken.moneyIncome.color
        /// Expenses use the primary text color with a "−" sign, never red.
        public static let expense = ColorToken.moneyExpense.color
        public static let transfer = ColorToken.moneyTransfer.color
        /// Negative balances, over budget, errors.
        public static let negative = ColorToken.moneyNegative.color
        /// Close to a budget limit and ahead of the month's pace.
        public static let warning = ColorToken.moneyWarning.color
    }

    enum Control {
        public static let track = ColorToken.controlTrack.color
        public static let thumb = ColorToken.controlThumb.color
    }

    enum Fill {
        public static let placeholder = ColorToken.fillPlaceholder.color
        public static let handle = ColorToken.fillHandle.color
    }

    enum TabBar {
        public static let item = ColorToken.tabBarItem.color
        public static let itemSelected = ColorToken.tabBarItemSelected.color
    }

    /// Categorical chart palette (pastel). Hues are assigned in order of share; anything past
    /// `count` slices goes into `other`. Always show percentages: the hues are below 3:1 on white.
    enum Chart {
        private static let palette: [ColorToken] = [
            .chartPastel1, .chartPastel2, .chartPastel3, .chartPastel4,
            .chartPastel5, .chartPastel6, .chartPastel7, .chartPastel8,
        ]

        public static let count = palette.count
        public static let other = ColorToken.chartPastelOther.color

        /// The color for the slice at `index`, or `other` past the last hue.
        public static func color(at index: Int) -> Color {
            palette.indices.contains(index) ? palette[index].color : other
        }
    }
}
