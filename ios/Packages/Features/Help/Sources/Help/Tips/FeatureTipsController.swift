import Analytics
import CoreUtilities
import HelpApi

@MainActor
protocol FeatureTipsControllerDeps {
    var tipKitClient: any TipKitClient { get }
    var analytics: any AnalyticsService { get }
    var tipPreviews: FeatureTipPreviews { get }
}

/// Sets TipKit up at launch and turns the actions features report into TipKit calls (ADR 0062).
///
/// One per app (`Container+Help`); `AppLaunchTasks.runBeforeFirstFrame()` calls `start()`.
@MainActor
public final class FeatureTipsController {
    typealias Deps = FeatureTipsControllerDeps

    // MARK: - Constructors

    init(
        deps: Deps,
        launchOptions: FeatureTipsLaunchOptions
    ) {
        self.deps = deps
        self.launchOptions = launchOptions
    }

    // MARK: - Public Methods

    /// Configures TipKit once, after the UI-test overrides it needs before configuring. A failure leaves
    /// the app without tips; nothing is shown.
    public func start() {
        guard !isStarted else { return }
        isStarted = true
        if launchOptions.resetsDatastore {
            resetDatastore()
        }
        applyTesting()
        do {
            try deps.tipKitClient.configure()
        } catch {
            Logger.shared.error("[FeatureTipsController] TipKit couldn't be configured: \(error.localizedDescription)")
            deps.analytics.trackError(layer: .presentation, error: error, operation: .open)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let launchOptions: FeatureTipsLaunchOptions
    private var isStarted = false
    /// "Hold + to speak" is previewed after the next new transaction is saved.
    private var isHoldToSpeakPreviewWaitingForSave = false
}

// MARK: - FeatureTipEventReporting

extension FeatureTipsController: FeatureTipEventReporting {
    public func report(_ event: FeatureTipEvent) {
        switch event {
        case .transactionSaved:
            deps.tipKitClient.donate(FeatureTipRuleEvents.transactionSaved)
            startHoldToSpeakPreviewIfWaiting()
        case .voiceInputOpened:
            invalidate(.holdToSpeak)
        case .splitSaved:
            invalidate(.splitReceipt)
        }
    }
}

// MARK: - FeatureTipPreviewing

extension FeatureTipsController: FeatureTipPreviewing {
    public func previewOnNextTrigger() {
        // Its anchor appears only with Add Transaction, so it can start now.
        deps.tipPreviews.start(.splitReceipt)
        // Its anchor, the tab bar +, is always on screen: it waits for the save it follows.
        isHoldToSpeakPreviewWaitingForSave = true
    }
}

// MARK: - Private Methods

private extension FeatureTipsController {
    /// The action happened: the tip and any preview of it go for good.
    func invalidate(_ id: FeatureTipID) {
        deps.tipKitClient.invalidate(id, previewID: nil)
        if let previewID = deps.tipPreviews.previewIDs[id] {
            deps.tipKitClient.invalidate(id, previewID: previewID)
        }
    }

    func startHoldToSpeakPreviewIfWaiting() {
        guard isHoldToSpeakPreviewWaitingForSave else { return }
        isHoldToSpeakPreviewWaitingForSave = false
        deps.tipPreviews.start(.holdToSpeak)
    }

    /// UI-test launches only; the testing overrides then keep tips off unless a test asks for them.
    func resetDatastore() {
        do {
            try deps.tipKitClient.resetDatastore()
        } catch {
            // Not tracked: only UI-test launches reset, and their analytics are off.
            Logger.shared.error("[FeatureTipsController] TipKit datastore couldn't be reset: \(error.localizedDescription)")
        }
    }

    func applyTesting() {
        switch launchOptions.testing {
        case .hideAll: deps.tipKitClient.hideAllTipsForTesting()
        case .showAll: deps.tipKitClient.showAllTipsForTesting()
        case .show(let ids): deps.tipKitClient.showTipsForTesting(ids)
        case nil: break
        }
    }
}
