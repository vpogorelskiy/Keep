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
    var favoriteRepository: FavoriteRepository { get }
    var tagRepository: TagRepository { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var analytics: any AnalyticsService { get }
}

/// Replaces the data on this device with a copy of a space file.
///
/// All local-only data of the previous space goes: also its favorites, unused tags and recent tags, which opening another
/// shared file (`OpenSharedFileUseCaseImpl` in Settings) keeps.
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
        do {
            try await deps.favoriteRepository.deleteAllFavorites()
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't delete the previous space's favorites: \(error)")
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .favorite, operation: .delete)
        }
        do {
            // Only the tags nothing uses; the copy's transactions bring their own.
            try await deps.tagRepository.saveAll([])
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't delete the previous space's unused tags: \(error)")
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .tag, operation: .delete)
        }
        // The forms suggest recent tags by name, even names that no tag has any more.
        deps.userDefaultsStorage.set([String](), forKey: UserDefaultsKey.recentTags.rawValue)
    }

    // MARK: - Private Variables

    private let deps: Deps

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[OpenSpaceCopy]"
    }
}
