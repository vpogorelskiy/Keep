import CoreUtilities

/// What Android knows about the permission to show notifications.
///
/// The app implements it over `POST_NOTIFICATIONS` and `NotificationManager`.
@MainActor
public protocol NotificationPermissionService: AnyObject {
    /// The permission; always there before Android 13.
    var isGranted: Bool { get }
    /// Whether the user turned off the app's notifications or its reminders in Android's settings.
    var isTurnedOff: Bool { get }
    /// Whether the user has answered the prompt on this installation. Android itself doesn't tell.
    var wasAsked: Bool { get }

    /// Shows the system's prompt and remembers that the user answered it.
    func request() async
}

/// `NotificationAuthorizing` on Android, with the meaning it has on iOS: asked once, then the settings decide.
@MainActor
public final class AndroidNotificationAuthorization: NotificationAuthorizing {
    // MARK: - Constructors

    public init(service: any NotificationPermissionService) {
        self.service = service
    }

    // MARK: - Public Methods

    public func permission() async -> NotificationPermission {
        if service.isGranted { return service.isTurnedOff ? .denied : .allowed }
        return service.wasAsked ? .denied : .notDetermined
    }

    /// Android has no quiet permission without a prompt, so there is nothing to ask for.
    public func requestQuietPermissionIfNeeded() async {}

    public func requestFullPermissionIfNeeded() async {
        guard await permission() == .notDetermined else { return }
        await service.request()
    }

    // MARK: - Private Variables

    private let service: any NotificationPermissionService
}
