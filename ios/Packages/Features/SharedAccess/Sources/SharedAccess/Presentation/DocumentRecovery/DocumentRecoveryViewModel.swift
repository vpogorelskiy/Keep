import Analytics
import CoreUtilities
import Foundation
import Observation
#if canImport(SkipFuse)
import SkipFuse
#endif
import SettingsApi
import SharedAccessApi
import StorageApi

/// Frozen states for screenshots, chosen by `--ui-recovery-case`.
public enum DocumentRecoveryPreviewCase: String {
    case fileProblem
    case stillCantOpen
    case tryingAgain
    case newFileSaved

    public var situation: DocumentRecoverySituation {
        .fileProblem
    }
}

/// Services `DocumentRecoveryViewModel` needs, supplied by the composition root.
@MainActor
public protocol DocumentRecoveryViewModelDeps {
    var storage: SharedSpaceStorage { get }
    var documentOpenCoordinator: any DocumentOpenCoordinating { get }
    var documentRecovery: DocumentRecovering { get }
    var openSharedFileUseCase: OpenSharedFileUseCase { get }
    var analytics: any AnalyticsService { get }
    var previewCase: DocumentRecoveryPreviewCase? { get }
    /// Developer tools: a file to show the "new file saved" follow-up for; `nil` when they haven't
    /// saved one. Shown once: Done clears it.
    var newFileSavedPreviewURL: URL? { get }
    /// Marks the developer tools' "new file saved" preview as shown.
    func clearNewFileSavedPreview()
}

/// State and actions of the blocking recovery screen.
@MainActor
@Observable
public final class DocumentRecoveryViewModel {
    public typealias Deps = DocumentRecoveryViewModelDeps

    enum Screen: Equatable {
        case fileProblem
        case newFileSaved(URL)
    }

    enum Action: Hashable {
        case tryAgain
        case useLocalStorage
        case saveToNewFile
        case openAnotherFile
        case shareFile
        case done
    }

    enum Feedback: Equatable {
        case stillCantOpen
        case actionFailed
    }

    // MARK: - Public Variables

    var storage: SharedSpaceStorage { deps.storage }
    /// Also behind the overlay that shows while a chosen file opens.
    var documentOpenCoordinator: any DocumentOpenCoordinating { deps.documentOpenCoordinator }
    private(set) var isRetrying = false
    private(set) var isWorking = false
    private(set) var feedback: Feedback?
    var isPickingFile = false {
        didSet { updatePause() }
    }
    var exportFileURL: URL? {
        didSet { updatePause() }
    }
    var isSharingFile = false
    /// A file opened from outside the app, waiting for the overwrite prompt.
    var incomingFileURL: URL?

    /// What the blocking screen shows: the saved-file follow-up, the problem, or nothing (the
    /// document is available again).
    ///
    /// The problem stays up while an action runs, even if the document becomes available first.
    var screen: Screen? {
        if let anySavedFileURL {
            return .newFileSaved(anySavedFileURL)
        }
        if let situation = deps.documentOpenCoordinator.recoverySituation {
            return Screen(situation)
        }
        return isWorking ? screenWhenActionStarted : nil
    }

    var primaryAction: Action? {
        switch screen {
        case .fileProblem: .tryAgain
        // A picked file is shared in the app that stores it.
        case .newFileSaved: storage == .pickedFile ? .done : .shareFile
        case nil: nil
        }
    }

    var cardActions: [Action] {
        switch screen {
        case .fileProblem: [.saveToNewFile, .openAnotherFile, .useLocalStorage]
        case .newFileSaved, nil: []
        }
    }

    var textAction: Action? {
        switch screen {
        case .newFileSaved: storage == .pickedFile ? nil : .done
        case .fileProblem, nil: nil
        }
    }

    /// A picked file is written while `exportFileURL` is still set: the picker closes first, and the storage can
    /// take many seconds.
    var isBusy: Bool {
        isRetrying || isWorking || (storage == .pickedFile && exportFileURL != nil)
    }

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
        applyPreviewCase()
    }

    // MARK: - Public Methods

    func perform(_ action: Action) {
        guard !isBusy else { return }
        deps.analytics.track(.documentRecoveryActionTapped(action.analyticsAction))
        switch action {
        case .tryAgain:
            isRetrying = true
            feedback = nil
            updatePause()
            Task { await finishTryAgain() }
        case .useLocalStorage:
            run { try await self.deps.documentRecovery.useLocalStorageFromThisDevice() }
        case .saveToNewFile:
            run { self.exportFileURL = try await self.deps.documentRecovery.prepareNewSharedFile() }
        case .openAnotherFile:
            isPickingFile = true
        case .shareFile:
            isSharingFile = true
        case .done:
            savedFileURL = nil
            deps.clearNewFileSavedPreview()
        }
    }

    /// The user confirmed the overwrite prompt for a file opened from outside the app.
    func openIncomingFile() {
        guard let url = incomingFileURL else { return }
        incomingFileURL = nil
        guard !isBusy else {
            CoreUtilities.Logger.shared.warning("[DocumentRecovery] not opening '\(url.lastPathComponent)': another action is running")
            return
        }
        openPickedFile(url)
    }

    /// The user confirmed the overwrite prompt for a file in the picker.
    func openPickedFile(_ url: URL) {
        run {
            do {
                try await self.deps.openSharedFileUseCase.execute(url: url)
            } catch DocumentOpenError.cancelled {
                CoreUtilities.Logger.shared.info("[DocumentRecovery] opening the chosen file was cancelled")
            }
        }
    }

    /// The system picker placed the new file at `url`.
    func adoptExportedFile(_ url: URL) {
        exportFileURL = nil
        run {
            try await self.deps.documentRecovery.adoptNewSharedFile(at: url)
            self.savedFileURL = url
        }
    }

    /// The new file couldn't be saved to the location the user chose.
    func exportFailed(_ error: Error) {
        exportFileURL = nil
        run { throw error }
    }

    // MARK: - Private Variables

    private let deps: Deps
    /// A new file this flow saved; the developer tools' preview shows through `deps` until Done.
    private var savedFileURL: URL?
    private var screenWhenActionStarted: Screen?

    private enum Constants {
        static let previewFileName = "Keep Space.keep"
    }
}

// MARK: - DocumentRecoveryHandling

extension DocumentRecoveryViewModel: DocumentRecoveryHandling {
    public var isShowing: Bool { screen != nil }

    /// Forgets the feedback once ``screen`` is gone, so a later problem doesn't open with it.
    public func screenClosed() {
        feedback = nil
    }

    /// It goes through the same overwrite prompt as Open Another File.
    public func confirmIncomingFile(_ url: URL) {
        guard url.isFileURL else {
            CoreUtilities.Logger.shared.warning("[DocumentRecovery] ignoring a URL that isn't a file: \(url.scheme ?? "")")
            return
        }
        // While an action runs, the prompt waits: Confirm only opens it once the screen is free.
        incomingFileURL = url
    }
}

// MARK: - Private Methods

private extension DocumentRecoveryViewModel {
    /// A new file saved by this flow, or the developer tools' preview of one.
    var anySavedFileURL: URL? {
        savedFileURL ?? deps.newFileSavedPreviewURL
    }

    func applyPreviewCase() {
        switch deps.previewCase {
        case .stillCantOpen:
            feedback = .stillCantOpen
        case .tryingAgain:
            isRetrying = true
        case .newFileSaved:
            savedFileURL = FileManager.default.temporaryDirectory.appendingPathComponent(Constants.previewFileName)
        default:
            break
        }
    }

    func finishTryAgain() async {
        let succeeded = await deps.documentOpenCoordinator.retry()
        isRetrying = false
        updatePause()
        feedback = succeeded ? nil : .stillCantOpen
    }

    /// Runs a screen action. A failure leaves everything as it was and says so on the screen.
    func run(_ operation: @escaping () async throws -> Void) {
        screenWhenActionStarted = screen
        isWorking = true
        feedback = nil
        updatePause()
        Task {
            do {
                try await operation()
            } catch {
                CoreUtilities.Logger.shared.error("[DocumentRecovery] action failed: \(error)")
                deps.analytics.trackError(layer: .presentation, error: error)
                feedback = .actionFailed
            }
            isWorking = false
            updatePause()
        }
    }

    func updatePause() {
        let paused = isBusy || isPickingFile || exportFileURL != nil
        deps.documentOpenCoordinator.setAutomaticChecksPaused(paused)
    }
}

private extension DocumentRecoveryViewModel.Screen {
    init(_ situation: DocumentRecoverySituation) {
        switch situation {
        case .fileProblem: self = .fileProblem
        }
    }
}

private extension DocumentRecoveryViewModel.Action {
    var analyticsAction: AnalyticsDocumentRecoveryAction {
        switch self {
        case .tryAgain: .tryAgain
        case .useLocalStorage: .useLocalStorage
        case .saveToNewFile: .saveToNewFile
        case .openAnotherFile: .openAnotherFile
        case .shareFile: .shareFile
        case .done: .done
        }
    }
}
