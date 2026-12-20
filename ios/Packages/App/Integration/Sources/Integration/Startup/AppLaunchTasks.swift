import Analytics
import AppLock
import AppUI
import CoreUI
import CoreUtilities
import Currencies
import CurrenciesApi
import DevTools
import FactoryKit
import Help
import MonetizationApi
import RecurringApi
import SharedAccess
import SharedAccessApi
import SQLiteStore
import TransactionsApi
import UIKit
import VoiceInput

/// Work the app runs once at launch, before or alongside the first screen.
///
/// Started from `KeepApp.init`; registered in `Container+AppUI`.
///
/// Every startup step is called from `run()`, in order; the services it uses do nothing
/// on their own when they are created. The one exception is the notification delegate, which
/// `KeepApp.init` sets before launch finishes (ADR 0036).
@MainActor
public final class AppLaunchTasks {
    // MARK: - Constructors

    init(
        appLockController: AppLockController,
        analyticsConsentController: AnalyticsConsentController,
        featureTipsController: FeatureTipsController,
        donationService: any DonationService,
        hydrationService: LocalStoreHydrationService,
        setupDefaultCurrencyIfNeededUseCase: SetupDefaultCurrencyIfNeededUseCase,
        documentOpenCoordinator: any DocumentOpenCoordinating,
        refreshCurrencyRatesIfNeededUseCase: RefreshCurrencyRatesIfNeededUseCaseImpl,
        pinAccountCurrenciesUseCase: PinAccountCurrenciesUseCase,
        fixtureLoader: FixtureLoading,
        notificationAuthorization: any NotificationAuthorizing,
        siriVoiceEntryProcessor: SiriVoiceEntryProcessor,
        recurringOccurrences: any RecurringOccurrencesRunning,
        recurringReminders: any RecurringRemindersScheduling,
        draftBadge: any DraftBadgeUpdating,
        launchFixtureName: String?
    ) {
        self.appLockController = appLockController
        self.analyticsConsentController = analyticsConsentController
        self.featureTipsController = featureTipsController
        self.donationService = donationService
        self.hydrationService = hydrationService
        self.setupDefaultCurrencyIfNeededUseCase = setupDefaultCurrencyIfNeededUseCase
        self.documentOpenCoordinator = documentOpenCoordinator
        self.refreshCurrencyRatesIfNeededUseCase = refreshCurrencyRatesIfNeededUseCase
        self.pinAccountCurrenciesUseCase = pinAccountCurrenciesUseCase
        self.fixtureLoader = fixtureLoader
        self.notificationAuthorization = notificationAuthorization
        self.siriVoiceEntryProcessor = siriVoiceEntryProcessor
        self.recurringOccurrences = recurringOccurrences
        self.recurringReminders = recurringReminders
        self.draftBadge = draftBadge
        self.launchFixtureName = launchFixtureName
    }

    // MARK: - Public Methods

    /// Synchronous steps that must finish before SwiftUI draws the first frame. Called from
    /// `KeepApp.init` right before `run()`.
    public func runBeforeFirstFrame() {
        // With App lock on, the lock screen has to be up before any data is drawn (ADR 0035).
        appLockController.start()
        // Before any event: switches Firebase on only when the user chose Share (ADR 0050). Runs after
        // `KeepApp` has registered the Firebase service.
        analyticsConsentController.start()
        // Before any view that anchors a tip appears (ADR 0062).
        featureTipsController.start()
    }

    public func run() async {
        // First, before any `await`: a background launch for an App Intent (Siri, Apple Pay) may end soon
        // after its draft is saved, and the badge has to follow it (ADR 0069).
        draftBadge.start()
        // Finishes donations StoreKit still holds (an approved Ask to Buy) and listens for more.
        donationService.start()
        // Before the document opens, so hydration sees it become available.
        await hydrationService.start()
        await setupCurrencies()
        pinAccountCurrenciesUseCase.start()
        // Returns without waiting; hydration runs once the document is available.
        documentOpenCoordinator.start()
        startSavingPendingSiriEntries()
        // Recurring occurrences due since the last run; the first run waits for hydration.
        recurringOccurrences.start()
        // No prompt: notifications are delivered quietly until the first in-app voice entry, or the
        // first recurring reminder, asks.
        await notificationAuthorization.requestQuietPermissionIfNeeded()
        // After the quiet permission, so the first schedule can reach the user.
        recurringReminders.start()
        await loadLaunchFixtureIfNeeded()
        if let url = sharedAccessPreviewCase?.incomingFileURL {
            Container.shared.incomingFileHandler().handle(url: url)
        }
        await refreshCurrencyRatesIfNeededUseCase.execute()
    }

    // MARK: - Private Variables

    private let appLockController: AppLockController
    private let analyticsConsentController: AnalyticsConsentController
    private let featureTipsController: FeatureTipsController
    private let donationService: any DonationService
    private let hydrationService: LocalStoreHydrationService
    private let setupDefaultCurrencyIfNeededUseCase: SetupDefaultCurrencyIfNeededUseCase
    private let documentOpenCoordinator: any DocumentOpenCoordinating
    private let refreshCurrencyRatesIfNeededUseCase: RefreshCurrencyRatesIfNeededUseCaseImpl
    private let pinAccountCurrenciesUseCase: PinAccountCurrenciesUseCase
    private let fixtureLoader: FixtureLoading
    private let notificationAuthorization: any NotificationAuthorizing
    private let siriVoiceEntryProcessor: SiriVoiceEntryProcessor
    private let recurringOccurrences: any RecurringOccurrencesRunning
    private let recurringReminders: any RecurringRemindersScheduling
    private let draftBadge: any DraftBadgeUpdating
    private var becameActiveObserver: NSObjectProtocol?
    /// From `--ui-fixture` (screenshot UI tests); `nil` in normal launches.
    private let launchFixtureName: String?
}

// MARK: - Private Methods

private extension AppLaunchTasks {
    /// Siri drafts the app was suspended before filling in (ADR 0036, 0037): now, and every time the
    /// app comes back. The processor runs one pass at a time and never handles a draft twice at once.
    func startSavingPendingSiriEntries() {
        guard becameActiveObserver == nil else { return }
        let processor = siriVoiceEntryProcessor
        Task { await processor.processPending() }
        becameActiveObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in await processor.processPending() }
        }
    }

    /// Default currency and first-launch pins. A failure is retried on the next launch.
    func setupCurrencies() async {
        do {
            try await setupDefaultCurrencyIfNeededUseCase.execute()
        } catch {
            Logger.shared.error("[AppLaunchTasks] Currency setup failed: \(error.localizedDescription)")
        }
    }

    /// Loads the `--ui-fixture` data once the document is open and hydrated.
    ///
    /// So the writes reach both the document and the local store instead of racing the first hydration.
    func loadLaunchFixtureIfNeeded() async {
        guard let launchFixtureName else { return }
        await hydrationService.waitUntilHydrated()
        do {
            _ = try await fixtureLoader.load(named: launchFixtureName)
        } catch {
            Logger.shared.error("[AppLaunchTasks] Loading fixture '\(launchFixtureName)' failed: \(error)")
        }
    }
}
