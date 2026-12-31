import CoreDomain
import SettingsApi
import StorageApi

public final class EraseDataUseCaseImpl: EraseDataUseCase {
    private let cloudSharing: CloudSharingConfigurable
    private let favoriteRepository: FavoriteRepository
    private let draftRepository: DraftRepository
    private let recurringRuleRepository: RecurringRuleRepository
    private let recurringReminderRepository: RecurringReminderRepository
    private let documentRecovery: DocumentRecovering

    public init(
        cloudSharing: CloudSharingConfigurable,
        favoriteRepository: FavoriteRepository,
        draftRepository: DraftRepository,
        recurringRuleRepository: RecurringRuleRepository,
        recurringReminderRepository: RecurringReminderRepository,
        documentRecovery: DocumentRecovering
    ) {
        self.cloudSharing = cloudSharing
        self.favoriteRepository = favoriteRepository
        self.draftRepository = draftRepository
        self.recurringRuleRepository = recurringRuleRepository
        self.recurringReminderRepository = recurringReminderRepository
        self.documentRecovery = documentRecovery
    }

    public func execute() async throws {
        // Resets the Automerge document to a fresh empty state and disables cloud sync.
        // Fires externalChangesSubject internally, which triggers
        // LocalStoreHydrationService.rehydrateFromAutomerge() on @MainActor — that clears
        // the synced tables of the local store and pushes empty data through the repository publishers.
        try await cloudSharing.resetToNewDocument()
        // Favorites are local-only, so the rebuild keeps them: erase them here.
        try await favoriteRepository.deleteAllFavorites()
        // Drafts are local-only too (ADR 0037).
        try await draftRepository.deleteAllDrafts()
        // Private recurring rules and this device's reminder settings are local-only too;
        // shared rules went with the document.
        try await recurringRuleRepository.deleteAllPrivateRules()
        try await recurringReminderRepository.deleteAllReminders()
        // Erasing is a request for the data to be gone, so nothing is kept for restoring it.
        await documentRecovery.deleteAllSnapshots()
    }
}
