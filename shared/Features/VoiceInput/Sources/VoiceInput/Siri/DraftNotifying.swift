import CoreUtilities
import Foundation

/// Tells the user what became of a Siri entry.
@MainActor
public protocol DraftNotifying {
    func postDraftSaved(
        _ summary: VoiceDraftSummary,
        spokenText: String,
        draftId: String
    ) async
    func postNotSaved(
        _ failure: VoiceEntryFailure,
        spokenText: String
    ) async
}

/// Never prompts and never posts. The app uses it under UI tests, so no permission alert covers the
/// screen; previews and unit tests use it too.
@MainActor
public final class SilentDraftNotifier: NotificationAuthorizing, DraftNotifying {
    public init() {}

    public func permission() async -> NotificationPermission { .notDetermined }
    public func requestQuietPermissionIfNeeded() async {}
    public func requestFullPermissionIfNeeded() async {}
    public func postDraftSaved(
        _ summary: VoiceDraftSummary,
        spokenText: String,
        draftId: String
    ) async {}
    public func postNotSaved(
        _ failure: VoiceEntryFailure,
        spokenText: String
    ) async {}
}
