import Foundation

/// A draft notification's `userInfo` (Siri entries, Apple Pay payments): the id of the draft that
/// tapping it opens (`DraftNotificationRouter`).
public enum DraftNotification {
    public static let draftIdKey = "draftId"

    /// Returns the `userInfo` for a notification that opens the draft.
    public static func userInfo(draftId: String) -> [AnyHashable: Any] {
        [draftIdKey: draftId]
    }

    /// The draft to open, or `nil` for any other notification.
    public static func draftId(from userInfo: [AnyHashable: Any]) -> String? {
        userInfo[draftIdKey] as? String
    }
}
