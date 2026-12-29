import CoreUtilities
import FactoryKit
import Foundation
import Observation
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
        await setupDefaultCurrency()
        // Returns without waiting; hydration runs once the document is available.
        documentOpener.start()
    }

    /// Retries a failed open and re-reads an open file.
    func appResumed() {
        guard isStarted else { return }
        documentOpener.appResumed()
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
    private var documentOpener: DocumentOpener { Container.shared.documentOpener() }
}

// MARK: - Private Methods

private extension AndroidLaunchTasks {
    /// The default currency from the device's locale, on the first launch.
    ///
    /// The first-launch pins are left for Currencies' use case, which seeds them once it runs here.
    func setupDefaultCurrency() async {
        let storage = Container.shared.userDefaultsStorage()
        guard storage.rawDefaultCurrencyId == nil, let code = DeviceLocale.current?.currency?.identifier else { return }
        do {
            let currencies = try await AndroidGetCurrenciesUseCase().execute()
            if let match = currencies.first(where: { $0.id.uppercased() == code.uppercased() }) {
                storage.set(match.id.uppercased(), forKey: .defaultCurrencyId)
                Logger.shared.info("[AndroidLaunchTasks] Default currency \(match.id.uppercased()) from the device locale")
            }
        } catch {
            Logger.shared.error("[AndroidLaunchTasks] Currency setup failed: \(error)")
        }
    }
}
