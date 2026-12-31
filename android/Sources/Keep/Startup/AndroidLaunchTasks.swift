import CoreUtilities
import Currencies
import CurrenciesApi
import FactoryKit
import Foundation
import Observation
import Recurring
import RecurringApi
import SQLiteStore
import StorageApi

/// Work the app runs once at launch, in the order of iOS's `AppLaunchTasks` (ADR 0019), for what Android has.
///
/// Services do nothing on their own when they are created: new launch work goes in `run()`.
@MainActor
final class AndroidLaunchTasks {
    // MARK: - Public Variables

    static let shared = AndroidLaunchTasks()

    // MARK: - Constructors

    private init() {}

    // MARK: - Public Methods

    /// Does the launch work once; later calls do nothing.
    func run() async {
        guard !isStarted else { return }
        isStarted = true
        // Before the document opens, so hydration sees it become available.
        await Container.shared.localStoreHydrationService().start()
        syncAppLanguage()
        await setupCurrencies()
        Container.shared.pinAccountCurrenciesUseCase().start()
        // Returns without waiting; hydration runs once the document is available.
        documentOpener.start()
        // Recurring occurrences due since the last run; the first run waits for hydration.
        Container.shared.recurringOccurrencesService().start()
        Container.shared.androidReminderService().updateChannel()
        Container.shared.recurringReminderScheduler().start()
        await Container.shared.refreshCurrencyRatesIfNeededUseCase().execute()
    }

    /// Retries a failed open, re-reads an open file and picks up a language chosen in Android's settings meanwhile.
    func appResumed() {
        guard isStarted else { return }
        syncAppLanguage()
        Container.shared.androidReminderService().updateChannel()
        documentOpener.appResumed()
        resumed.send(())
    }

    /// A value each time the app returns to the foreground after its launch, from the call on.
    func resumptions() -> AsyncStream<Void> {
        resumed.events()
    }

    /// Folds the changes appended to the space file into a compact one and stops checking a shared one.
    func appPaused() {
        guard isStarted else { return }
        documentOpener.appPaused()
        Container.shared.localSpaceFileProvider().compactOpenFile()
        Container.shared.spaceFileProvider().compactOpenFile()
    }

    // MARK: - Private Variables

    private var isStarted = false
    private let resumed = EventBroadcast<Void>()
    private var documentOpener: DocumentOpener { Container.shared.documentOpener() }
}

// MARK: - Private Methods

private extension AndroidLaunchTasks {
    /// Default currency and first-launch pins, from the device's locale. A failure is retried on the next launch.
    func setupCurrencies() async {
        guard let locale = DeviceLocale.current else { return }
        do {
            try await SetupDefaultCurrencyIfNeededUseCaseImpl(deps: CurrencySetupDeps(), locale: locale).execute()
        } catch {
            Logger.shared.error("[AndroidLaunchTasks] Currency setup failed: \(error)")
        }
    }

    /// Shows in Settings the language chosen in Android's own settings, which can change it too.
    func syncAppLanguage() {
        var storage = Container.shared.userDefaultsStorage()
        let language = AppLanguageSetting().current().map(AppLanguage.curatedId)
        if storage.appUILanguage != language {
            storage.appUILanguage = language
        }
    }
}

private struct CurrencySetupDeps: SetupDefaultCurrencyIfNeededUseCaseImplDeps {
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { Container.shared.currencyPreferencesStore() }
}
