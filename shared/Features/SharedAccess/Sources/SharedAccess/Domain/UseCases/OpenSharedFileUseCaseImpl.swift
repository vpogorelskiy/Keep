import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import SettingsApi
import StorageApi

public protocol OpenSharedFileUseCaseImplDeps {
    var cloudSharing: CloudSharingConfigurable { get }
    var documentRecovery: DocumentRecovering { get }
    var draftRepository: DraftRepository { get }
    var recurringRuleRepository: RecurringRuleRepository { get }
    var recurringReminderRepository: RecurringReminderRepository { get }
    var analytics: any AnalyticsService { get }
}

/// Opens another space file and links the app to it.
public final class OpenSharedFileUseCaseImpl: OpenSharedFileUseCase {
    public typealias Deps = OpenSharedFileUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute(url: URL) async throws {
        // Opening a file replaces the data on this device. A failed snapshot stops the replace.
        try await deps.documentRecovery.snapshotCurrentData()
        try await deps.cloudSharing.openExistingSharedFile(url: url)
        // The file is already open, so a failed cleanup only leaves stale local data behind: log it,
        // don't fail the open.
        // Private recurring rules and reminder settings belong to the previous file. They
        // go before the drafts: a generator run started by the new file's hydration in between
        // could otherwise draft the old file's private rules again.
        do {
            try await deps.recurringRuleRepository.deleteAllPrivateRules()
        } catch {
            Logger.shared.error("[OpenSharedFile] Can't delete the previous file's private recurring rules: \(error)")
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .recurringRule, operation: .delete)
        }
        do {
            try await deps.recurringReminderRepository.deleteAllReminders()
        } catch {
            Logger.shared.error("[OpenSharedFile] Can't delete the previous file's recurring reminder settings: \(error)")
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .recurringRule, operation: .delete)
        }
        // Drafts point at the old file's accounts and categories (ADR 0037).
        do {
            try await deps.draftRepository.deleteAllDrafts()
        } catch {
            Logger.shared.error("[OpenSharedFile] Can't delete the previous file's drafts: \(error)")
            // Drafts are reported as transactions, like the generator's draft cleanup.
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .transaction, operation: .delete)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
}
