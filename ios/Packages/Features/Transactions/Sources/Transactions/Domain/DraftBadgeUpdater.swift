#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreUtilities
import Foundation
import TransactionsApi

@MainActor
public protocol DraftBadgeUpdaterDeps {
    var observeDraftsUseCase: ObserveDraftsUseCase { get }
    var badgeSetter: any AppBadgeSetting { get }
    var appBecameActivePublisher: AnyPublisher<Void, Never> { get }
}

@MainActor
public final class DraftBadgeUpdater: DraftBadgeUpdating {
    public typealias Deps = DraftBadgeUpdaterDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func start() {
        guard !isStarted else { return }
        isStarted = true
        deps.observeDraftsUseCase.execute()
            .map(\.count)
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] count in self?.requestBadge(count) }
            .store(in: &cancellables)
        // iOS doesn't keep a count set while badges weren't allowed, so it's set again each time the
        // app becomes active.
        deps.appBecameActivePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.requestBadgeAgain() }
            .store(in: &cancellables)
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var cancellables: Set<AnyCancellable> = []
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
    func requestBadge(_ count: Int) {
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
