import Combine
import Foundation
import UIKit

/// UIKit's app lifecycle notifications as publishers, for services whose Domain code can't import UIKit.
struct AppLifecycleNotifications {
    // MARK: - Public Variables

    var center: NotificationCenter = .default

    var willEnterForeground: AnyPublisher<Void, Never> {
        publisher(for: UIApplication.willEnterForegroundNotification)
    }

    /// Also after a system alert (a permission prompt) closes.
    var didBecomeActive: AnyPublisher<Void, Never> {
        publisher(for: UIApplication.didBecomeActiveNotification)
    }

    var significantTimeChange: AnyPublisher<Void, Never> {
        publisher(for: UIApplication.significantTimeChangeNotification)
    }
}

// MARK: - Private Methods

private extension AppLifecycleNotifications {
    func publisher(for name: Notification.Name) -> AnyPublisher<Void, Never> {
        center.publisher(for: name).map { _ in () }.eraseToAnyPublisher()
    }
}
