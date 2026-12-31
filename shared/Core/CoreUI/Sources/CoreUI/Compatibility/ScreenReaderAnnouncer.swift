import SwiftUI

#if SKIP
/// Has TalkBack read a message, through the activity's window.
final class ScreenReaderAnnouncer {
    init() {}

    /// Call it on the main thread. Android ignores it while no screen reader is on.
    func announce(_ message: String) {
        UIApplication.shared.androidActivity?.window?.decorView?.announceForAccessibility(message)
    }
}
#endif
