import Analytics
import Combine
import CoreUtilities
import Foundation
import SettingsApi
import SharedAccessApi
import StorageApi

/// What the incoming-file sheet shows.
enum IncomingFileState: Equatable {
    /// iCloud is downloading the file before the app can tell what it is.
    case downloading(spaceName: String)
    case decision(IncomingFileCase)
    /// After Use This File: offer to invite people to the file the app now uses.
    case inviteOffer(spaceName: String, fileURL: URL)
}

/// A choice on the incoming-file sheet that the coordinator carries out.
enum IncomingFileAction: Equatable {
    /// Join, Use on This iPhone, Use This File, Switch, Replace with Copy, and Not Now on the Invite
    /// People offer.
    case confirm
    /// Open a Copy (View only share).
    case openCopy
    /// ✕, Cancel, OK on Couldn't Open, Not Now on Update Required, or the sheet swiped away.
    case dismiss
}

/// Services `IncomingFileCoordinator` needs, supplied by the composition root (Integration).
@MainActor
public protocol IncomingFileCoordinatorDeps {
    var spaceFileInspector: SpaceFileInspecting { get }
    var openSharedFileUseCase: OpenSharedFileUseCase { get }
    var openSpaceCopyUseCase: OpenSpaceCopyUseCase { get }
    var analytics: any AnalyticsService { get }
    /// The data on this device, read once launch hydration has finished; `.unknown` when it can't be
    /// counted.
    func localData() async -> LocalDataImpact
    func syncNow() async
}

/// Classifies an incoming file before anything is shown (ADR 0038), keeps the sheet's state, and
/// runs the chosen action. Replacing the data always goes through a snapshot first; nothing merges.
@MainActor
public final class IncomingFileCoordinator: ObservableObject {
    public typealias Deps = IncomingFileCoordinatorDeps

    // MARK: - Public Variables

    @Published private(set) var state: IncomingFileState?
    @Published private(set) var openError: DocumentOpenError?
    /// Working out what the current file is.
    private(set) var inspectionTask: Task<Void, Never>?
    /// The open or copy the user confirmed. A later one waits for it, so two never replace the data
    /// at once.
    private(set) var openTask: Task<Void, Never>?

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func handle(url: URL) {
        guard url.isFileURL else {
            Logger.shared.warning("IncomingFileCoordinator: ignoring a URL that isn't a file: \(url.scheme ?? "")")
            return
        }
        inspectionTask?.cancel()
        generation += 1
        state = nil
        let current = generation
        inspectionTask = Task { [weak self] in await self?.inspect(url, generation: current) }
    }

    func perform(_ action: IncomingFileAction) {
        if case .decision(let decision)? = state {
            deps.analytics.track(.incomingFileActionTapped(action.analyticsAction, fileCase: decision.analyticsCase))
        }
        switch (action, state) {
        case (.dismiss, _):
            inspectionTask?.cancel()
            generation += 1
            state = nil
        case (.confirm, .decision(let decision)):
            state = nil
            confirm(decision)
        case (.confirm, .inviteOffer):
            state = nil
        case (.openCopy, .decision(.viewOnlyShare(let space, _))):
            state = nil
            open(space.url, asCopy: true, inviteAfterwards: false)
        default:
            Logger.shared.warning("IncomingFileCoordinator: \(action) doesn't apply to \(String(describing: state))")
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let upToDateSubject = PassthroughSubject<String, Never>()
    /// Bumped by every new file and dismissal, so a stale inspection can't change the state.
    private var generation = 0
}

// MARK: - IncomingFileHandling

extension IncomingFileCoordinator: IncomingFileHandling {
    public var isActive: Bool { state != nil }
    public var isActivePublisher: AnyPublisher<Bool, Never> { $state.map { $0 != nil }.removeDuplicates().eraseToAnyPublisher() }
    public var upToDatePublisher: AnyPublisher<String, Never> { upToDateSubject.eraseToAnyPublisher() }
    public var openErrorPublisher: AnyPublisher<DocumentOpenError?, Never> { $openError.eraseToAnyPublisher() }

    public func dismiss() {
        perform(.dismiss)
    }

    public func clearOpenError() {
        openError = nil
    }
}

// MARK: - Private Methods

private extension IncomingFileCoordinator {
    func inspect(_ url: URL, generation current: Int) async {
        let name = url.deletingPathExtension().lastPathComponent
        do {
            let facts = try await deps.spaceFileInspector.inspect(url: url) { [weak self] in
                Task { @MainActor in
                    // The hop can land after the decision is already shown: never go back from it.
                    guard let self, self.generation == current, self.state == nil else { return }
                    self.state = .downloading(spaceName: name)
                }
            }
            let linkedSpaceName = await deps.spaceFileInspector.linkedFileFacts()?.spaceName
            let localData = await deps.localData()
            guard generation == current, !Task.isCancelled else { return }
            show(IncomingFileClassifier.classify(facts, linkedSpaceName: linkedSpaceName, localData: localData))
        } catch DocumentOpenError.cancelled {
            Logger.shared.info("IncomingFileCoordinator: inspecting '\(url.lastPathComponent)' was cancelled")
        } catch is CancellationError {
            Logger.shared.info("IncomingFileCoordinator: inspecting '\(url.lastPathComponent)' was cancelled")
        } catch {
            guard generation == current else { return }
            Logger.shared.error("IncomingFileCoordinator: can't inspect '\(url.lastPathComponent)': \(error)")
            state = .decision(.unreadable(spaceName: name))
        }
    }

    func show(_ decision: IncomingFileCase) {
        Logger.shared.info("IncomingFileCoordinator: \(decision)")
        deps.analytics.track(.incomingFileClassified(decision.analyticsCase))
        if case .alreadyActive(let spaceName) = decision {
            state = nil
            upToDateSubject.send(spaceName)
            Task { [deps] in await deps.syncNow() }
            return
        }
        state = .decision(decision)
    }

    func confirm(_ decision: IncomingFileCase) {
        switch decision {
        case .switchShared(let space, _), .join(let space, _), .useSharedAsOwner(let space, _):
            open(space.url, asCopy: false, inviteAfterwards: false)
        case .useOwnFile(let space, _):
            open(space.url, asCopy: false, inviteAfterwards: true)
        case .copy(let space, _, _):
            open(space.url, asCopy: true, inviteAfterwards: false)
        case .alreadyActive, .viewOnlyShare, .unreadable, .newerFormat:
            break
        }
    }

    func open(_ url: URL, asCopy: Bool, inviteAfterwards: Bool) {
        let previous = openTask
        let current = generation
        openTask = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            do {
                if asCopy {
                    try await deps.openSpaceCopyUseCase.execute(url: url)
                } else {
                    try await deps.openSharedFileUseCase.execute(url: url)
                }
                // A newer file took over meanwhile: its sheet wins.
                if inviteAfterwards, generation == current {
                    state = .inviteOffer(spaceName: url.deletingPathExtension().lastPathComponent, fileURL: url)
                }
            } catch DocumentOpenError.cancelled {
                Logger.shared.info("IncomingFileCoordinator: opening '\(url.lastPathComponent)' was cancelled")
            } catch {
                Logger.shared.error("IncomingFileCoordinator: opening '\(url.lastPathComponent)' failed: \(error)")
                openError = error as? DocumentOpenError ?? .readFailed(description: error.localizedDescription)
            }
        }
    }
}

// MARK: - Analytics

extension IncomingFileCase {
    var analyticsCase: AnalyticsIncomingFileCase {
        switch self {
        case .alreadyActive: .alreadyActive
        case .switchShared: .switchShared
        case .join: .join
        case .useSharedAsOwner: .useOnThisDevice
        case .useOwnFile: .useOwnFile
        case .copy: .copy
        case .viewOnlyShare: .viewOnlyShare
        case .unreadable: .unreadable
        case .newerFormat: .newerFormat
        }
    }
}

extension IncomingFileAction {
    var analyticsAction: AnalyticsIncomingFileAction {
        switch self {
        case .confirm: .confirm
        case .openCopy: .openCopy
        case .dismiss: .dismiss
        }
    }
}
