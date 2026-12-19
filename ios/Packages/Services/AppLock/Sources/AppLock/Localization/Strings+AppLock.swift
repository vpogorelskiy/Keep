import Assets
import Foundation

public extension Strings {
    enum AppLock {
        public static let title = String(
            localized: "appLock.title",
            defaultValue: "{appName} is locked",
            bundle: .module
        ).resolvingAppName()

        public static let subtitle = String(
            localized: "appLock.subtitle",
            defaultValue: "Unlock to see your expenses.",
            bundle: .module
        )

        public static let unlockWithFaceID = String(
            localized: "appLock.unlock_face_id",
            defaultValue: "Unlock with Face ID",
            bundle: .module
        )

        public static let unlockWithTouchID = String(
            localized: "appLock.unlock_touch_id",
            defaultValue: "Unlock with Touch ID",
            bundle: .module
        )

        public static let unlockWithOpticID = String(
            localized: "appLock.unlock_optic_id",
            defaultValue: "Unlock with Optic ID",
            bundle: .module
        )

        /// The button when the device has only a passcode.
        public static let unlock = String(
            localized: "appLock.unlock",
            defaultValue: "Unlock",
            bundle: .module
        )

        /// Shown by the system under Touch ID and on the passcode screen.
        public static let unlockReason = String(
            localized: "appLock.unlock_reason",
            defaultValue: "Unlock {appName} to see your expenses.",
            bundle: .module
        ).resolvingAppName()
    }
}
