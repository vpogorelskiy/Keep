import CoreUtilities
import Foundation
import VoiceInput

/// Records what would be shown to the user and which permissions were asked for.
@MainActor
final class RecordingDraftNotifier: NotificationAuthorizing, DraftNotifying {
    // MARK: - Public Variables

    var currentPermission: NotificationPermission = .allowed
    private(set) var quietRequests = 0
    private(set) var fullRequests = 0
    private(set) var saved: [(summary: VoiceDraftSummary, spokenText: String, draftId: String)] = []
    private(set) var notSaved: [(failure: VoiceEntryFailure, spokenText: String)] = []

    // MARK: - Public Methods

    func permission() async -> NotificationPermission {
        currentPermission
    }

    func requestQuietPermissionIfNeeded() async {
        quietRequests += 1
    }

    func requestFullPermissionIfNeeded() async {
        fullRequests += 1
    }

    func postDraftSaved(
        _ summary: VoiceDraftSummary,
        spokenText: String,
        draftId: String
    ) async {
        saved.append((summary, spokenText, draftId))
    }

    func postNotSaved(
        _ failure: VoiceEntryFailure,
        spokenText: String
    ) async {
        notSaved.append((failure, spokenText))
    }
}
