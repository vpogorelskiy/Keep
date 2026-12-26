import CoreUtilities
import Foundation
import IntroGuideApi
import Observation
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
@Observable
final class AppRootViewModel {
    // MARK: - Constructors

    init(deps: AppRootViewModelDeps) {
        documentOpenCoordinator = deps.documentOpenCoordinator
        incomingFileCoordinator = deps.incomingFileCoordinator
        introGuideStatus = deps.introGuideStatus
    }

    // MARK: - Public Variables

    /// Whether the synced document is open, opening, or unavailable (and why).
    var availability: DocumentAvailability {
        documentOpenCoordinator.availability
    }

    /// The first-launch intro (IntroGuide) has steps left, such as "Share usage statistics" (ADR 0050): it
    /// covers the tabs.
    var isShowingIntroGuide: Bool {
        introGuideStatus.isPending
    }

    /// Why a file handed to the app couldn't be opened.
    var documentOpenError: DocumentOpenError? {
        incomingFileCoordinator.openError
    }

    /// Drives the error alert; dismissing it clears the error.
    var isShowingOpenError: Bool {
        get { documentOpenError != nil }
        set {
            guard !newValue else { return }
            incomingFileCoordinator.clearOpenError()
        }
    }

    /// Streams a request to close everything presented, until the reading task is cancelled.
    ///
    /// `MainTabView` reads it from a `.task` at the root, which is never covered.
    func dismissPresentationsRequests() -> AsyncStream<Void> {
        dismissPresentations.events()
    }

    // MARK: - Public Methods

    func cancelOpen() {
        documentOpenCoordinator.cancelOpen()
    }

    /// Closes everything presented, discarding unsaved input: the recovery screen is taking over.
    func dismissEverythingPresented() {
        incomingFileCoordinator.dismiss()
        dismissPresentations.send(())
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
    private let introGuideStatus: any IntroGuideStatusProviding
    private let dismissPresentations = EventBroadcast<Void>()
}
