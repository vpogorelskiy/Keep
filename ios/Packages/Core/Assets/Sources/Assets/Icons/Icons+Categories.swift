import Foundation

extension Icons {
    /// Icons for Categories feature.
    public enum Categories {
        /// SF Symbol for empty states and chrome. A category's own icon is a catalogue id
        /// (`CatalogIconID` in the Icons package), never this constant.
        public static let `default` = "folder"

        // Icon options array for user selection
        public static let iconOptions: [String] = [
            "folder",
            "cart",
            "car",
            "house",
            "airplane",
            "fork.knife",
            "cup.and.saucer",
            "gamecontroller",
            "book",
            "film",
            "music.note",
            "heart",
            "star",
            "flame",
            "drop",
            "leaf",
            "sun.max",
            "moon",
            "cloud",
            "snowflake",
            "bolt",
            "bell",
            "gift"
        ]

        public static let reorder = "arrow.up.arrow.down"
        public static let delete = "trash"

        // MARK: - UI Icons
        public static let editIcon = "pencil"
        public static let chevronRight = "chevron.right"
        public static let chevronDown = "chevron.down"

        // Reorder grip shown on root rows in edit mode (whole-section drag affordance)
        public static let reorderGrip = "line.3.horizontal"
    }
}
