import Foundation

extension Icons {
    /// Icons for Accounts feature.
    public enum Accounts {
        /// SF Symbol for empty states and chrome. A account's own icon is a catalogue id
        /// (`CatalogIconID` in the Icons package), never this constant.
        public static let `default` = "glyph.wallet"

        /// "Add Account" row at the end of the accounts list.
        public static let add = "glyph.plus"

        /// Accent star after the default account's name in the accounts list and the account picker.
        public static let defaultIndicator = "glyph.star.fill"
        /// Leading swipe action "Set as Default" on an account row.
        public static let setDefault = "glyph.star"
        /// Trailing swipe action on an account row.
        public static let swipeDelete = "glyph.trash"
        public static let noneWarning = "glyph.warning-circle"
        /// Badge on the account form's icon that opens the icon picker.
        public static let editIcon = "glyph.pencil-simple"
        /// "…" toolbar button that opens the Group-by menu.
        public static let groupingMenu = "glyph.dots-three"
    }
}
