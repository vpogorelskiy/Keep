import Foundation

extension Icons {
    /// SF Symbols used by the shared Calm Native components in CoreUI.
    public enum DesignSystem {
        public static let chevronLeft = "chevron.left"
        public static let chevronRight = "chevron.right"
        public static let chevronDown = "chevron.down"
        /// Trailing accessory of rows that open a web page outside the app.
        public static let externalLink = "arrow.up.right"
        public static let close = "xmark"
        public static let clear = "xmark.circle.fill"
        public static let confirm = "checkmark"
        public static let selected = "checkmark.circle.fill"
        public static let unselected = "circle"
        public static let search = "magnifyingglass"
        public static let keypadDelete = "delete.backward"
        public static let add = "plus"
        /// Opens the tag picker from a row of tag chips.
        public static let tag = "tag"
        public static let tagSelected = "checkmark"

        /// Sample icons shown in the developer-only design system gallery.
        public enum Gallery {
            public static let settings = "gearshape"
            public static let reorder = "arrow.up.arrow.down"
            public static let tag = "tag"
            public static let categories = "folder"
            public static let sharedAccess = "person.2.fill"
            public static let locked = "lock.fill"
            public static let delete = "trash"
            public static let move = "arrow.right"
            public static let uncategorized = "tray"
        }
    }
}
