import Foundation

public extension Icons {
    /// Shared access: the Settings screen and the sheets for files opened from outside the app.
    enum SharedAccess {
        public static let sharedSpace = "glyph.users.fill"
        public static let owner = "glyph.user-circle"
        public static let canEdit = "glyph.pencil-simple"
        public static let viewOnly = "glyph.eye"
        public static let replacesData = "glyph.warning.fill"
        public static let lastChange = "glyph.calendar-blank"
        public static let iCloud = "glyph.cloud"
        public static let switchSpace = "glyph.arrows-left-right"
        public static let copy = "glyph.copy"
        public static let ownFile = "glyph.file-text"
        public static let downloading = "glyph.cloud-arrow-down"
        public static let unreadable = "glyph.warning"
        public static let updateApp = "glyph.arrow-square-down"
        public static let invitePeople = "glyph.export"
        public static let showInFiles = "glyph.folder"
        public static let spaceName = "glyph.pencil-simple"
        public static let offline = "glyph.wifi-slash"
        /// The recovery screen: the space file can't be opened.
        public static let documentProblem = "glyph.cloud-slash"
        /// The recovery screen: a new space file was saved.
        public static let documentSaved = "glyph.check-circle.fill"
        public static let clearText = "glyph.x-circle.fill"
    }
}
