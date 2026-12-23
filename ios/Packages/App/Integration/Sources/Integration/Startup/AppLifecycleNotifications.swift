import CoreUtilities
import Foundation
import UIKit

/// UIKit's app lifecycle notifications as streams, for services whose Domain code can't import UIKit.
///
/// Each stream has a value for every notification posted from the call on.
struct AppLifecycleNotifications {
    // MARK: - Public Variables

    var center: NotificationCenter = .default

    // MARK: - Public Methods

    func willEnterForeground() -> AsyncStream<Void> {
        center.events(named: UIApplication.willEnterForegroundNotification)
    }

    /// Also after a system alert (a permission prompt) closes.
    func didBecomeActive() -> AsyncStream<Void> {
        center.events(named: UIApplication.didBecomeActiveNotification)
    }

    func significantTimeChanges() -> AsyncStream<Void> {
        center.events(named: UIApplication.significantTimeChangeNotification)
    }
}
