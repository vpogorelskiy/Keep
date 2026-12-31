import CoreUtilities
import Foundation
import TagsApi

extension GetTagsUseCase {
    /// The tag names voice input may match. Tags are only a hint, so a failure to load them leaves
    /// none to match (logged); the transcript is still interpreted.
    func namesForMatching() async -> [String] {
        do {
            return try await execute().map(\.name)
        } catch is CancellationError {
            Logger.shared.info("[VoiceInput] Loading tags cancelled")
            return []
        } catch {
            Logger.shared.error("[VoiceInput] Can't load tags, matching none: \(error)")
            return []
        }
    }
}
