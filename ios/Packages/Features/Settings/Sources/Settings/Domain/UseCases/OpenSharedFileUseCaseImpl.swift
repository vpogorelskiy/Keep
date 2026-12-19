import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import SettingsApi
import StorageApi

public final class OpenSharedFileUseCaseImpl: OpenSharedFileUseCase {
    public init(
        cloudSharing: CloudSharingConfigurable,
        documentRecovery: DocumentRecovering,
        draftRepository: DraftRepository,
        recurringRuleRepository: RecurringRuleRepository,
        recurringReminderRepository: RecurringReminderRepository,
        analytics: any AnalyticsService
    ) {
        self.cloudSharing = cloudSharing
        self.documentRecovery = documentRecovery
        self.draftRepository = draftRepository
        self.recurringRuleRepository = recurringRuleRepository
        self.recurringReminderRepository = recurringReminderRepository
        self.analytics = analytics
    }

    public func execute(url: URL) async throws {
        // Opening a file replaces the data on this device. A failed snapshot stops the replace.
        try await documentRecovery.snapshotCurrentData()
        try await cloudSharing.openExistingSharedFile(url: url)
        // The file is already open, so a failed cleanup only leaves stale local data behind: log it,
        // don't fail the open.
        // Private recurring rules and reminder settings belong to the previous file. They
        // go before the drafts: a generator run started by the new file's hydration in between
        // could otherwise draft the old file's private rules again.
        do {
            try await recurringRuleRepository.deleteAllPrivateRules()
        } catch {
            Logger.shared.error("[OpenSharedFile] Can't delete the previous file's private recurring rules: \(error)")
            analytics.trackError(layer: .localStore, error: error, entityType: .recurringRule, operation: .delete)
        }
        do {
            try await recurringReminderRepository.deleteAllReminders()
        } catch {
            Logger.shared.error("[OpenSharedFile] Can't delete the previous file's recurring reminder settings: \(error)")
            analytics.trackError(layer: .localStore, error: error, entityType: .recurringRule, operation: .delete)
        }
        // Drafts point at the old file's accounts and categories (ADR 0037).
        do {
            try await draftRepository.deleteAllDrafts()
        } catch {
            Logger.shared.error("[OpenSharedFile] Can't delete the previous file's drafts: \(error)")
            // Drafts are reported as transactions, like the generator's draft cleanup.
            analytics.trackError(layer: .localStore, error: error, entityType: .transaction, operation: .delete)
        }
    }

    private let cloudSharing: CloudSharingConfigurable
    private let documentRecovery: DocumentRecovering
    private let draftRepository: DraftRepository
    private let recurringRuleRepository: RecurringRuleRepository
    private let recurringReminderRepository: RecurringReminderRepository
    private let analytics: any AnalyticsService
}
