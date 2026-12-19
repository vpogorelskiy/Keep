import Foundation

/// Centralized SF Symbols icon names for all features.
public enum Icons {
    /// Icons for AppUI feature.
    public enum AppUI {
        /// Bottom tab bar symbols. `*Selected` is the filled variant, shown when that
        /// tab is active.
        public enum Tab {
            public static let home = "house"
            public static let homeSelected = "house.fill"
            public static let transactions = "list.bullet"
            public static let transactionsSelected = "list.bullet"
            public static let add = "plus"
            public static let budget = "calendar.badge.checkmark"
            public static let budgetSelected = "calendar.badge.checkmark"
            public static let overview = "chart.pie"
            public static let overviewSelected = "chart.pie.fill"
        }

        // MARK: - Navigation
        public static let chevronLeft = "chevron.left"
        public static let chevronRight = "chevron.right"
        public static let chevronUp = "chevron.up"
        public static let chevronDown = "chevron.down"

        // MARK: - Actions
        public static let close = "xmark"
        /// Gear button in the top-left of every tab; opens the Settings sheet.
        public static let settings = "gearshape"
        public static let add = "plus"
        public static let checkmark = "checkmark"

        /// Recovery screen: the space file can't be opened.
        public static let documentProblem = "icloud.slash"
        /// Recovery screen: the new space file was saved.
        public static let documentSaved = "checkmark.circle.fill"
    }

    /// Common UI icons used across features.
    public enum Common {
        // MARK: - Status
        public static let error = "exclamationmark.triangle"
        public static let success = "checkmark"
        public static let warning = "exclamationmark.circle"

        // MARK: - Circle Actions
        public static let closeCircle = "xmark.circle.fill"
    }
}
