import Foundation

extension Icons {
    /// SF Symbols used by the shared Calm Native components in CoreUI.
    public enum DesignSystem {
        public static let chevronLeft = "glyph.caret-left"
        public static let chevronRight = "glyph.caret-right"
        public static let chevronDown = "glyph.caret-down"
        /// Trailing accessory of rows that open a web page outside the app.
        public static let externalLink = "glyph.arrow-up-right"
        public static let close = "glyph.x"
        public static let clear = "glyph.x-circle.fill"
        public static let confirm = "glyph.check"
        public static let selected = "glyph.check-circle.fill"
        public static let unselected = "glyph.circle"
        public static let search = "glyph.magnifying-glass"
        public static let keypadDelete = "glyph.backspace"
        public static let add = "glyph.plus"
        /// Opens the tag picker from a row of tag chips.
        public static let tag = "glyph.tag"
        public static let tagSelected = "glyph.check"

        /// Sample icons shown in the developer-only design system gallery.
        public enum Gallery {
            public static let settings = "glyph.gear"
            public static let reorder = "glyph.arrows-down-up"
            public static let tag = "glyph.tag"
            public static let categories = "glyph.folder"
            public static let sharedAccess = "glyph.users.fill"
            public static let locked = "glyph.lock.fill"
            public static let delete = "glyph.trash"
            public static let move = "glyph.arrow-right"
            public static let uncategorized = "glyph.tray"
        }
    }
}
