import Analytics
import Combine
import CoreUtilities
import Foundation
import SettingsApi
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
    var documentOpenCoordinator: any DocumentOpenCoordinating { get }
    var documentRecovery: DocumentRecovering { get }
    var openSharedFileUseCase: OpenSharedFileUseCase { get }
    var analytics: any AnalyticsService { get }
    var previewCase: DocumentRecoveryPreviewCase? { get }
    /// Developer tools: a file to show the "new file saved" follow-up for.
    var newFileSavedPreviewPublisher: AnyPublisher<URL, Never> { get }
}

/// State and actions of the blocking recovery screen.
@MainActor
final class DocumentRecoveryViewModel: ObservableObject {
    typealias Deps = DocumentRecoveryViewModelDeps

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

    @Published private(set) var screen: Screen?
    @Published private(set) var isRetrying = false
    @Published private(set) var isWorking = false
    @Published private(set) var feedback: Feedback?
    @Published var isPickingFile = false {
        didSet { updatePause() }
    }
    @Published var exportFileURL: URL? {
        didSet { updatePause() }
    }
    @Published var isSharingFile = false
    /// A file opened from outside the app, waiting for the overwrite prompt.
    @Published var incomingFileURL: URL?

    var primaryAction: Action? {
        switch screen {
        case .fileProblem: .tryAgain
        case .newFileSaved: .shareFile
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
        case .newFileSaved: .done
        case .fileProblem, nil: nil
        }
    }

    var isBusy: Bool {
        isRetrying || isWorking
    }

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
        applyPreviewCase()
        deps.documentOpenCoordinator.recoverySituationPublisher
            .removeDuplicates()
            .sink { [weak self] in
                self?.situation = $0
                self?.updateScreen()
            }
            .store(in: &cancellables)
        deps.newFileSavedPreviewPublisher
            .sink { [weak self] in
                self?.savedFileURL = $0
                self?.updateScreen()
            }
            .store(in: &cancellables)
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
            updateScreen()
        }
    }

    /// A file opened from outside the app while this screen is up: it goes through the same
    /// overwrite prompt as Open Another File.
    func confirmIncomingFile(_ url: URL) {
        guard url.isFileURL else {
            Logger.shared.warning("[DocumentRecovery] ignoring a URL that isn't a file: \(url.scheme ?? "")")
            return
        }
        // While an action runs, the prompt waits: Confirm only opens it once the screen is free.
        incomingFileURL = url
    }

    /// The user confirmed the overwrite prompt for a file opened from outside the app.
    func openIncomingFile() {
        guard let url = incomingFileURL else { return }
        incomingFileURL = nil
        guard !isBusy else {
            Logger.shared.warning("[DocumentRecovery] not opening '\(url.lastPathComponent)': another action is running")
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
                Logger.shared.info("[DocumentRecovery] opening the chosen file was cancelled")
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

    // MARK: - Private Variables

    private let deps: Deps
    private var cancellables = Set<AnyCancellable>()
    private var situation: DocumentRecoverySituation?
    private var savedFileURL: URL?

    private enum Constants {
        static let previewFileName = "Keep Space.keep"
    }
}

// MARK: - Private Methods

private extension DocumentRecoveryViewModel {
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
        isWorking = true
        feedback = nil
        updatePause()
        Task {
            do {
                try await operation()
            } catch {
                Logger.shared.error("[DocumentRecovery] action failed: \(error)")
                feedback = .actionFailed
            }
            isWorking = false
            updatePause()
            updateScreen()
        }
    }

    /// The screen stays up while an action finishes, even if the document becomes available first.
    func updateScreen() {
        if let savedFileURL {
            screen = .newFileSaved(savedFileURL)
        } else if let situation {
            screen = Screen(situation)
        } else if !isWorking, screen != nil {
            screen = nil
            feedback = nil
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
