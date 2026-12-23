import Foundation

/// Centralized icon names for all features: Phosphor glyphs (`glyph.<id>`, drawn with `Image(icon:)`) and the
/// few SF Symbols the app keeps (ADR 0051).
public enum Icons {
    /// Icons for AppUI feature.
    public enum AppUI {
        /// Bottom tab bar symbols. `*Selected` is the filled variant, shown when that
        /// tab is active.
        public enum Tab {
            public static let home = "glyph.house-simple"
            public static let homeSelected = "glyph.house-simple.fill"
            public static let transactions = "glyph.list-bullets"
            public static let transactionsSelected = "glyph.list-bullets.fill"
            public static let add = "glyph.plus"
            public static let budget = "glyph.calendar-check"
            public static let budgetSelected = "glyph.calendar-check.fill"
            public static let overview = "glyph.chart-pie-slice"
            public static let overviewSelected = "glyph.chart-pie-slice.fill"
        }

        // MARK: - Navigation
        public static let chevronLeft = "glyph.caret-left"
        public static let chevronRight = "glyph.caret-right"
        public static let chevronUp = "glyph.caret-up"
        public static let chevronDown = "glyph.caret-down"

        // MARK: - Actions
        public static let close = "glyph.x"
        /// Gear button in the top-left of every tab; opens the Settings sheet.
        public static let settings = "glyph.gear"
        public static let add = "glyph.plus"
        public static let checkmark = "glyph.check"

        /// Recovery screen: the space file can't be opened.
        public static let documentProblem = "glyph.cloud-slash"
        /// Recovery screen: the new space file was saved.
        public static let documentSaved = "glyph.check-circle.fill"
    }

    /// Common UI icons used across features.
    public enum Common {
        // MARK: - Status
        public static let error = "glyph.warning"
        public static let success = "glyph.check"
        public static let warning = "glyph.warning-circle"

        // MARK: - Circle Actions
        public static let closeCircle = "glyph.x-circle.fill"
    }
}
