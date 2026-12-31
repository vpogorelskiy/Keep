#if os(Android)
import Foundation

public extension Notification.Name {
    /// The user left the app: posted from the activity's `onStop`, App lock on or off.
    ///
    /// UIKit's `didEnterBackgroundNotification`, which SkipUI has no native counterpart of. A view's `scenePhase` can't
    /// stand in for it: with App lock on, views don't update from the moment the app is left until the unlock (ADR 0090).
    static let appDidEnterBackground = Notification.Name("KeepAppDidEnterBackground")
}
#endif
