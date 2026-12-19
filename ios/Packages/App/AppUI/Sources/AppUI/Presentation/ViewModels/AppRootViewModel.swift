import Combine
import IntroGuideApi
import Foundation
import SharedAccessApi
import StorageApi

/// Services `AppRootViewModel` needs, supplied by the composition root (Integration).
@MainActor
public protocol AppRootViewModelDeps {
    var documentOpenCoordinator: any DocumentOpenCoordinating { get }
    var incomingFileCoordinator: any IncomingFileHandling { get }
    var introGuideStatus: any IntroGuideStatusProviding { get }
}

/// Where `AppRootView` sends a file opened from outside the app.
enum IncomingURLRoute: Equatable {
    case recoveryPrompt
    case incomingFiles
}

/// State and actions of `AppRootView`.
///
/// Progress of a file the user chose to open, files handed to the app, and whether the first-launch intro
/// still covers the tabs.
@MainActor
final class AppRootViewModel: ObservableObject {
    // MARK: - Constructors

    init(deps: AppRootViewModelDeps) {
        documentOpenCoordinator = deps.documentOpenCoordinator
        incomingFileCoordinator = deps.incomingFileCoordinator
        isShowingIntroGuide = deps.introGuideStatus.isPending

        documentOpenCoordinator.availabilityPublisher
            .removeDuplicates()
            .sink { [weak self] in self?.availability = $0 }
            .store(in: &cancellables)
        incomingFileCoordinator.openErrorPublisher
            .sink { [weak self] in self?.incomingFileOpenError = $0 }
            .store(in: &cancellables)
        // Emits on the main actor: the status provider is `@MainActor`.
        deps.introGuideStatus.isPendingPublisher
            .sink { [weak self] in self?.isShowingIntroGuide = $0 }
            .store(in: &cancellables)
    }

    // MARK: - Public Variables

    /// Whether the synced document is open, opening, or unavailable (and why).
    @Published private(set) var availability: DocumentAvailability = .closed

    /// The first-launch intro (IntroGuide) has steps left, such as "Share usage statistics" (ADR 0050): it
    /// covers the tabs.
    @Published private(set) var isShowingIntroGuide: Bool

    /// Why a file handed to the app couldn't be opened.
    var documentOpenError: DocumentOpenError? {
        incomingFileOpenError
    }

    /// Drives the error alert; dismissing it clears the error.
    var isShowingOpenError: Bool {
        get { documentOpenError != nil }
        set {
            guard !newValue else { return }
            incomingFileCoordinator.clearOpenError()
        }
    }

    /// Asks `MainTabView` to close its sheets when the recovery screen takes over.
    var dismissPresentationsPublisher: AnyPublisher<Void, Never> {
        dismissPresentationsSubject.eraseToAnyPublisher()
    }

    // MARK: - Public Methods

    func cancelOpen() {
        documentOpenCoordinator.cancelOpen()
    }

    /// Closes everything presented, discarding unsaved input: the recovery screen is taking over.
    func dismissEverythingPresented() {
        incomingFileCoordinator.dismiss()
        dismissPresentationsSubject.send()
    }

    /// A `.keep` file handed to the app. While the recovery screen is up it goes through that screen's
    /// overwrite prompt; otherwise to `IncomingFileHandling`, whose classification decides what it
    /// offers.
    @discardableResult
    func handleOpenURL(_ url: URL, isRecoveryShowing: Bool = false) -> IncomingURLRoute {
        guard !isRecoveryShowing else { return .recoveryPrompt }
        incomingFileCoordinator.handle(url: url)
        return .incomingFiles
    }

    // MARK: - Private Variables

    private let documentOpenCoordinator: any DocumentOpenCoordinating
    private let incomingFileCoordinator: any IncomingFileHandling
    private var cancellables = Set<AnyCancellable>()
    private let dismissPresentationsSubject = PassthroughSubject<Void, Never>()

    @Published private var incomingFileOpenError: DocumentOpenError?
}
