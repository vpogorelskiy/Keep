import CoreUtilities
import Foundation
import TransactionsApi

@MainActor
public protocol DraftBadgeUpdaterDeps {
    var observeDraftsUseCase: ObserveDraftsUseCase { get }
    var badgeSetter: any AppBadgeSetting { get }
    /// A value each time the app becomes active, from the call on.
    func appBecameActive() -> AsyncStream<Void>
}

@MainActor
public final class DraftBadgeUpdater: DraftBadgeUpdating {
    public typealias Deps = DraftBadgeUpdaterDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    deinit {
        readers.forEach { $0.cancel() }
    }

    // MARK: - Public Methods

    public func start() {
        guard !isStarted else { return }
        isStarted = true
        // Both streams exist before their tasks run, so nothing sent after `start()` is missed.
        let drafts = deps.observeDraftsUseCase.execute()
        let activations = deps.appBecameActive()
        readers = [
            Task { [weak self] in
                for await drafts in drafts {
                    self?.draftsChanged(count: drafts.count)
                }
            },
            // iOS doesn't keep a count set while badges weren't allowed, so it's set again each time the
            // app becomes active.
            Task { [weak self] in
                for await _ in activations {
                    self?.requestBadgeAgain()
                }
            }
        ]
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var readers: [Task<Void, Never>] = []
    private var isStarted = false
    private var latestCount: Int?
    /// A count arrived that the running (or next) write hasn't set yet.
    private var needsWrite = false
    private var writeLoop: Task<Void, Never>?

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[DraftBadge]"
    }
}

// MARK: - Private Methods

private extension DraftBadgeUpdater {
    func draftsChanged(count: Int) {
        // A draft edited or filled in doesn't change the count.
        guard count != latestCount else { return }
        latestCount = count
        needsWrite = true
        startWriteLoopIfNeeded()
    }

    func requestBadgeAgain() {
        // Nothing read yet: the first count sets the badge anyway.
        guard latestCount != nil else { return }
        needsWrite = true
        startWriteLoopIfNeeded()
    }

    /// Runs one write at a time, always of the latest count, so an older count never lands after a newer one.
    func startWriteLoopIfNeeded() {
        guard writeLoop == nil else { return }
        writeLoop = Task { [weak self] in
            await self?.writeWhileNeeded()
        }
    }

    func writeWhileNeeded() async {
        while needsWrite, let count = latestCount {
            needsWrite = false
            do {
                try await deps.badgeSetter.setBadgeCount(count)
            } catch {
                Logger.shared.error("\(Constants.logTag) Setting the badge to \(count) failed: \(error)")
            }
        }
        writeLoop = nil
    }
}
