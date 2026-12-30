import Foundation

/// How long the app may stay in the background before App lock asks to unlock again.
///
/// Raw values are stored in UserDefaults and sent with analytics; don't change them.
public enum AppLockDelay: String, CaseIterable, Identifiable, Sendable {
    case immediately
    case oneMinute = "one_minute"
    case fiveMinutes = "five_minutes"

    // MARK: - Public Variables

    public var id: String { rawValue }

    public var interval: TimeInterval {
        switch self {
        case .immediately: 0
        case .oneMinute: Constants.minute
        case .fiveMinutes: Constants.minute * 5
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let minute: TimeInterval = 60
    }
}
