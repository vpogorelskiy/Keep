import AppleSystemUI
import AppUI
import CoreUI
import CoreUtilities
import DevTools
import FactoryKit
import Help
@testable import Icons
import SQLiteStore
import XCTest
@testable import Integration

/// Every key Integration registers resolves: a key that needs an unregistered one would otherwise only fail
/// at launch. A new registration in `DI/` gets a line here.
///
/// Resolved as in a UI-test launch: the notifiers of a normal launch need `UNUserNotificationCenter`, which
/// doesn't exist in a test without an app host.
@MainActor
final class ContainerRegistrationsTests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        arguments = CommandLine.arguments
        CommandLine.arguments.append(AppLaunchArguments.uiTesting)
        Container.shared.reset()
        // Test classes run in parallel: don't share the store's file on disk (ADR 0056).
        let store = try LocalStore.inMemory()
        Container.shared.localStore.register { store }
    }

    override func tearDown() {
        CommandLine.arguments = arguments
        Container.shared.reset()
        super.tearDown()
    }

    func testIntegrationKeys_resolve() {
        let container = Container.shared

        _ = container.accountsViewsFactory()
        _ = container.appBadgeSetter()
        _ = container.appLaunchTasks()
        _ = container.appRootViewFactory()
        _ = container.automergeStore()
        _ = container.automergeStoreImpl()
        _ = container.budgetsViewsFactory()
        _ = container.currenciesViewsFactory()
        _ = container.devToolsDeps()
        _ = container.documentOpenCoordinator()
        _ = container.documentRecoveryViewModel()
        _ = container.draftBadgeUpdater()
        _ = container.draftNotificationRouter()
        _ = container.exportViewsFactory()
        _ = container.favoritesViewsFactory()
        _ = container.featureTipAnchoring()
        _ = container.fixtureLoader()
        _ = container.generateRecurringOccurrencesUseCase()
        _ = container.getBudgetMonthSummaryUseCase()
        _ = container.iconPickerViewsFactory()
        _ = container.iconSuggester()
        _ = container.importTransactionsUseCase()
        _ = container.incomingFileCoordinator()
        _ = container.incomingFileHandler()
        _ = container.localStore()
        _ = container.localStoreHydrationService()
        _ = container.backgroundTaskExtender()
        _ = container.connectivityService()
        _ = container.overviewViewsFactory()
        _ = container.pinAccountCurrenciesUseCase()
        _ = container.platformPresenters()
        _ = container.recurringOccurrencesRunner()
        _ = container.recurringOccurrencesService()
        _ = container.recurringReminderScheduler()
        _ = container.recurringViewsFactory()
        _ = container.saveTransactionWithRepeatUseCase()
        _ = container.seedDefaultDataUseCase()
        _ = container.settingsViewsFactory()
        _ = container.sharedAccessViewsFactory()
        _ = container.siriVoiceEntryProcessor()
        _ = container.siriVoiceEntryRunner()
        _ = container.supportCardViewModel()
        _ = container.syncWriteGate()
        _ = container.tagsViewsFactory()
        _ = container.transactionsViewsFactory()
        _ = container.voiceInputViewsFactory()
        _ = container.voiceRecognitionLocale()
        _ = container.speechRecognizer()
        _ = container.draftNotifier()
        _ = container.notificationAuthorization()
        _ = container.walletPaymentNotifier()
        _ = container.walletPaymentRunner()
        _ = container.walletPaymentsViewsFactory()
    }

    /// UI tests never touch the simulator's icon.
    func testPlatformPresenters_onIOS_areTheUIKitOnes() {
        XCTAssertTrue(Container.shared.platformPresenters() is ApplePlatformPresenters)
    }

    func testAppBadgeSetter_underUITests_isSilent() {
        XCTAssertTrue(Container.shared.appBadgeSetter() is SilentBadgeSetter)
    }

    /// One updater, so badge writes run one at a time.
    func testDraftBadgeUpdater_isASingleton() {
        let first = Container.shared.draftBadgeUpdater()
        let second = Container.shared.draftBadgeUpdater()

        XCTAssertTrue(first === second)
    }

    /// The shell resolves features only through `appUIDeps`.
    func testAppUIDeps_resolveEveryDependency() {
        let deps = Container.shared.appUIDeps()

        XCTAssertTrue(deps is ContainerAppUIDeps)
        _ = deps.aboutViewsFactory
        _ = deps.accountsViewsFactory
        _ = deps.budgetsViewsFactory
        _ = deps.categoriesViewsFactory
        _ = deps.currenciesViewsFactory
        _ = deps.exportViewsFactory
        _ = deps.favoritesViewsFactory
        _ = deps.iconPickerViewsFactory
        _ = deps.overviewViewsFactory
        _ = deps.recurringViewsFactory
        _ = deps.settingsViewsFactory
        _ = deps.sharedAccessViewsFactory
        _ = deps.tagsViewsFactory
        _ = deps.transactionsViewsFactory
        _ = deps.voiceInputViewsFactory
        _ = deps.walletPaymentsViewsFactory
        _ = deps.getFavoritesUseCase
        _ = deps.incomingFileHandler
        _ = deps.draftNotificationRouter
        _ = deps.supportCardViewModel
        _ = deps.makeDevAddTransactionsScreen()
        _ = deps.makeDevDocumentRecoveryScreen()
        _ = deps.makeDevDataStoreInspectorScreen()
    }

    // MARK: - Private Variables

    private var arguments: [String] = []

    func testConnectivityService_IsTheSystemMonitorAndOneInstance() {
        let first = Container.shared.connectivityService()

        XCTAssertTrue(first is NetworkReachability)
        XCTAssertTrue(first as AnyObject === Container.shared.connectivityService() as AnyObject)
    }

    func testIconSuggester_FindsBaseFormsWithNaturalLanguageAndIsOneInstance() {
        let suggester = Container.shared.iconSuggester()

        XCTAssertTrue(suggester.lemmatizer is NLWordLemmatizer)
        XCTAssertTrue(suggester === Container.shared.iconSuggester())
    }

    func testBackgroundTaskExtender_IsTheUIApplicationOne() {
        XCTAssertTrue(Container.shared.backgroundTaskExtender() is UIApplicationBackgroundTasks)
    }
}
