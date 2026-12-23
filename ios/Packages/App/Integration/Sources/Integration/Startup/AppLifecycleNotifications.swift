import CoreUtilities
import Foundation
import UIKit

/// UIKit's app lifecycle notifications as streams, for services whose Domain code can't import UIKit.
///
/// A stream follows notifications from the call on. Posts that arrive while its reader is busy count as one.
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
