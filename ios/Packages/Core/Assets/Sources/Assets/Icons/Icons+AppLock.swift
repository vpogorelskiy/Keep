import Foundation

public extension Icons {
    /// App lock: the Settings rows and the lock screen's button.
    enum AppLock {
        public static let faceID = "faceid"
        public static let touchID = "touchid"
        public static let opticID = "opticid"
        /// No biometrics: the device passcode only.
        public static let passcode = "glyph.lock"
        /// Settings › Privacy › Require.
        public static let delay = "glyph.timer"
    }
}
