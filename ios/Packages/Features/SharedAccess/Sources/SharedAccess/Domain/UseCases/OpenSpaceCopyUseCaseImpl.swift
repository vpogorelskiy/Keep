import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import SharedAccessApi
import StorageApi

public protocol OpenSpaceCopyUseCaseImplDeps {
    var cloudSharing: CloudSharingConfigurable { get }
    var documentRecovery: DocumentRecovering { get }
    var draftRepository: DraftRepository { get }
    var recurringRuleRepository: RecurringRuleRepository { get }
    var recurringReminderRepository: RecurringReminderRepository { get }
    var analytics: any AnalyticsService { get }
}

/// Replaces the data on this device with a copy of a space file. Cleans up like opening another
/// file (`OpenSharedFileUseCaseImpl` in Settings): the local-only data of the previous space goes.
public final class OpenSpaceCopyUseCaseImpl: OpenSpaceCopyUseCase {
    public typealias Deps = OpenSpaceCopyUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute(url: URL) async throws {
        // A copy replaces the data on this device. A failed snapshot stops the replace.
        try await deps.documentRecovery.snapshotCurrentData()
        try await deps.cloudSharing.openCopyLocally(from: url)
        // The copy is already open, so a failed cleanup only leaves stale local data behind: log
        // it, don't fail the open.
        // Private recurring rules and reminder settings belong to the previous space. They
        // go before the drafts: a generator run started by the copy's hydration in between could
        // otherwise draft the old space's private rules again. The reminder scheduler sees both
        // changes and reschedules from the copy's shared rules.
        do {
            try await deps.recurringRuleRepository.deleteAllPrivateRules()
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't delete the previous space's private recurring rules: \(error)")
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .recurringRule, operation: .delete)
        }
        do {
            try await deps.recurringReminderRepository.deleteAllReminders()
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't delete the previous space's recurring reminder settings: \(error)")
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .recurringRule, operation: .delete)
        }
        // Drafts point at the old space's accounts and categories (ADR 0037).
        do {
            try await deps.draftRepository.deleteAllDrafts()
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't delete the previous space's drafts: \(error)")
            // Drafts are reported as transactions, like the generator's draft cleanup.
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .transaction, operation: .delete)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[OpenSpaceCopy]"
    }
}
