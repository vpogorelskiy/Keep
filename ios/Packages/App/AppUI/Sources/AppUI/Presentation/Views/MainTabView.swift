import AccountsApi
import Analytics
import Assets
import BudgetsApi
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import FavoritesApi
import HelpApi
import Icons
import Monetization
import OverviewApi
import SharedAccessApi
import SwiftUI
import TransactionsApi

/// The five slots in the bottom tab bar. `.add` is never the active selection — see
/// `MainTabView.tabSelection` — it exists only so the system tab bar renders a plus
/// icon in the middle slot. The raw value is what `UserDefaultsKey.selectedTab` stores.
enum AppTab: String, Hashable {
    case home
    case transactions
    case add
    case budget
    case overview
}

/// The five-slot tab bar plus the sheet it presents.
///
/// Owns the single sheet destination presented for every entry point — the transaction
/// form, favorite form, voice input, account form, and Settings — so they overlay the tab bar and
/// keep their pickers on a `NavigationPath` of their own. The `\.sheetPresenter`
/// environment value is installed here so any descendant can present them.
struct MainTabView: View {
    // MARK: - Public Variables

    /// The tab used last (`UserDefaultsKey.selectedTab`), Home on the first launch.
    @State private var selectedTab: AppTab

    /// The sheet currently presented on top of the tab bar (transaction, favorite,
    /// voice input, or account form). Presented as a sheet so it overlays the tab bar
    /// and keeps its pickers on a `NavigationPath` of its own.
    @State private var presentedSheet: SheetDestination?

    /// A message that outlives the sheet that sent it (`\.toastPresenter`).
    @State private var toast: Toast?

    /// Bumped on every tab bar tap (including re-selecting the active tab) to fire a
    /// light haptic via `.sensoryFeedback`.
    @State private var tabTapCount = 0

    /// Receives gear button taps from every tab root (`TabNavigationScreen`).
    @State private var settingsHandler = SettingsNavigationHandler()

    /// Set by tab content that hides the tab bar (Transactions search).
    ///
    /// The "+" hit area hides too, so it doesn't cover the content that takes the bar's place.
    @State private var tabBarVisibility = TabBarVisibility()

    /// The First day of week setting: every `DatePicker` and chart below follows it (`\.calendar`).
    ///
    /// `@Observable`: reading `calendar` in `body` redraws the tab view when the setting changes.
    private let appCalendar = Container.shared.appCalendar()

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
    @Injected(\.analyticsService) private var analytics: any AnalyticsService

    private var incomingFiles: IncomingFileHandling { deps.incomingFileHandler }

    /// Holds a notification tap until the tab view is on screen, then opens it.
    @State private var notificationNavigator = NotificationTapNavigator()

    /// Closes the open sheet, and anything presented over it, when the recovery screen takes over.
    /// The root is never covered, so the request stream is always read.
    private let dismissPresentationsRequests: () -> AsyncStream<Void>

    // MARK: - Constructors

    init(dismissPresentationsRequests: @escaping () -> AsyncStream<Void>) {
        self.dismissPresentationsRequests = dismissPresentationsRequests
        _selectedTab = State(
            initialValue: AppTab.launchTab(storedRawValue: Container.shared.userDefaultsStorage().selectedTab)
        )
    }

    // MARK: - Computed Properties

    /// Selecting `.add` opens the transaction form instead of switching tabs, so
    /// `selectedTab` never becomes `.add` and the previously active tab stays selected.
    /// The fallback behind `AddTabHitArea`.
    ///
    /// The primary path is `AddTabHitArea`, whose overlay intercepts the tap before the system tab bar button
    /// ever sees it.
    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { selectedTab },
            set: { newValue in
                tabTapCount += 1
                guard newValue != .add else {
                    presentedSheet = .transaction(destination: .add(prefill: nil))
                    return
                }
                selectedTab = newValue
            }
        )
    }

    // MARK: - Public Methods

    var body: some View {
        ZStack {
            tabView
                .environment(\.tabBarVisibility, tabBarVisibility)

            if !tabBarVisibility.isHidden {
                AddTabHitArea {
                    presentedSheet = .transaction(destination: .add(prefill: nil))
                } voiceAction: {
                    handleVoiceInputHold()
                }
            }
        }
        .sheet(item: $presentedSheet) { destination in
            AppSheet(destination: destination)
                .onDisappear { analytics.track(.sheetDismissed(screen: destination.analyticsScreen)) }
        }
        .environment(\.sheetPresenter, SheetPresenter { destination in
            presentedSheet = destination
        })
        .toast($toast)
        .environment(\.toastPresenter, ToastPresenter { toast = $0 })
        .environment(\.settingsNavigationHandler, settingsHandler)
        .environment(\.calendar, appCalendar.calendar)
        // The root is never covered, so no request can arrive while nobody reads.
        .task {
            for await _ in settingsHandler.openSettingsRequests() {
                openSettings()
            }
        }
        // The root is never covered, so no request can arrive while nobody reads.
        .task {
            for await _ in dismissPresentationsRequests() {
                presentedSheet = nil
            }
        }
        // `initial`: a file or a tap that launched the app is there before the tab view is.
        .onChange(of: incomingFiles.isActive, initial: true) { _, isActive in
            updateIncomingFileSheet(isActive: isActive)
        }
        .onChange(of: incomingFiles.pendingUpToDateSpaceName, initial: true) { _, spaceName in
            guard let spaceName else { return }
            toast = Toast(message: Strings.AppUI.incomingFileUpToDate(spaceName), icon: Icons.Settings.toastDone)
            incomingFiles.clearPendingUpToDateSpaceName()
        }
        .onChange(of: presentedSheet) { oldSheet, newSheet in
            if oldSheet == .incomingFile, newSheet == nil, incomingFiles.isActive {
                // Swiped away.
                incomingFiles.dismiss()
            } else if newSheet == nil {
                // A form closed: a file that waited for it can show now.
                updateIncomingFileSheet(isActive: incomingFiles.isActive)
            }
        }
        .onChange(of: selectedTab) { _, tab in
            if let rawValue = tab.storedRawValue {
                Container.shared.userDefaultsStorage().selectedTab = rawValue
            }
        }
        .onAppear {
            applyNotificationPresentation(notificationNavigator.appeared(current: notificationPresentation))
        }
        // A tapped Siri draft notification (ADR 0036) or recurring reminder.
        .onChange(of: deps.draftNotificationRouter.targetToOpen, initial: true) { _, target in
            guard let target else { return }
            deps.draftNotificationRouter.targetOpened()
            applyNotificationPresentation(notificationNavigator.receive(target, current: notificationPresentation))
        }
    }

    // MARK: - Private Methods

    /// Gear button on every tab: opens Settings as a sheet over the current tab, which
    /// keeps its selection and scroll position underneath.
    private func openSettings() {
        presentedSheet = .settings
    }

    private var tabView: some View {
        TabView(selection: tabSelection) {
            // Home: favorites, This month, Balance
            TabNavigationScreen { path in
                homeView(path)
            }
            .tag(AppTab.home)
            .accessibilityIdentifier(UITestIdentifiers.TabBar.home)
            .tabItem {
                Image(icon: selectedTab == .home
                      ? Icons.AppUI.Tab.homeSelected
                      : Icons.AppUI.Tab.home)
                .environment(\.symbolVariants, .none)
                .accessibilityLabel(UITestIdentifiers.TabBar.home)
                .accessibilityIdentifier(UITestIdentifiers.TabBar.home)
            }

            TabNavigationScreen { path in
                transactionsView(path)
            }
            .tag(AppTab.transactions)
            .accessibilityIdentifier(UITestIdentifiers.TabBar.transactions)
            .tabItem {
                Image(icon: selectedTab == .transactions
                      ? Icons.AppUI.Tab.transactionsSelected
                      : Icons.AppUI.Tab.transactions)
                .environment(\.symbolVariants, .none)
                .accessibilityLabel(UITestIdentifiers.TabBar.transactions)
                .accessibilityIdentifier(UITestIdentifiers.TabBar.transactions)
            }

            Color.clear
                .tag(AppTab.add)
                .tabItem {
                    Image(icon: Icons.AppUI.Tab.add)
                        .environment(\.symbolVariants, .none)
                        .accessibilityLabel(UITestIdentifiers.TabBar.add)
                        .accessibilityIdentifier(UITestIdentifiers.TabBar.add)
                }

            // Budget (in the former Accounts slot; Accounts opens from Home's Balance card and Settings › Manage)
            TabNavigationScreen { path in
                budgetView(path)
            }
            .tag(AppTab.budget)
            .accessibilityIdentifier(UITestIdentifiers.TabBar.budget)
            .tabItem {
                Image(icon: selectedTab == .budget
                      ? Icons.AppUI.Tab.budgetSelected
                      : Icons.AppUI.Tab.budget)
                .environment(\.symbolVariants, .none)
                .accessibilityLabel(UITestIdentifiers.TabBar.budget)
                .accessibilityIdentifier(UITestIdentifiers.TabBar.budget)
            }

            TabNavigationScreen { path in
                overviewView(path)
            }
            .tag(AppTab.overview)
            .accessibilityIdentifier(UITestIdentifiers.TabBar.overview)
            .tabItem {
                Image(icon: selectedTab == .overview
                      ? Icons.AppUI.Tab.overviewSelected
                      : Icons.AppUI.Tab.overview)
                .environment(\.symbolVariants, .none)
                .accessibilityLabel(UITestIdentifiers.TabBar.overview)
                .accessibilityIdentifier(UITestIdentifiers.TabBar.overview)
            }
        }
        .tint(AppColors.accent)
        .sensoryFeedback(.impact(weight: .light), trigger: tabTapCount)
    }

    private func transactionsView(_ path: Binding<NavigationPath>) -> some View {
        deps.transactionsViewsFactory.buildTransactionsListView()
            .navigationTitle(Strings.Common.transactionsTitle)
            .transactionsRouter(path: path)
            .categoriesRouter(path: path)
            .accountsRouter(path: path)
    }

    private func overviewView(_ path: Binding<NavigationPath>) -> some View {
        deps.overviewViewsFactory.buildOverviewView(
            parentCategoryId: nil,
            title: nil,
            initialSelectedPeriod: nil
        )
        // The support card at its top decides each time Overview shows (ADR 0045).
        .onAppear { deps.supportCardViewModel.evaluate() }
        .overviewRouter(path: path)
        .transactionsRouter(path: path)
        .categoriesRouter(path: path)
        .accountsRouter(path: path)
    }
}

// MARK: - Private Methods

private extension MainTabView {
    /// Each section gets its own action handler: `.actionHandler`s don't chain, so one handler for the
    /// whole screen would drop the other sections' actions. Screens they push get the handler too.
    func homeView(_ path: Binding<NavigationPath>) -> some View {
        HomeScreen(
            favorites: deps.favoritesViewsFactory.buildHomeFavoritesView()
                .favoritesRouter(path: path),
            month: deps.budgetsViewsFactory.buildHomeMonthCardView()
                .actionHandler(handleBudgetsAction),
            balance: deps.accountsViewsFactory.buildHomeBalanceCardView()
                .accountsActionHandler(path: path)
        )
        // Destinations live on the stack root, not on the sections inside the scroll view (ADR 0048).
        .favoritesPushRouter(path: path)
        .accountsRouter(path: path)
        .transactionsRouter(path: path)
        .categoriesRouter(path: path)
    }

    /// The Budget tab root; its actions open the plan editor sheet.
    func budgetView(_ path: Binding<NavigationPath>) -> some View {
        deps.budgetsViewsFactory.buildBudgetView()
            .actionHandler(handleBudgetsAction)
    }

    /// The Budget tab's and Home's This month card's actions.
    ///
    /// The plan editor sheet, or a switch to the Budget tab (Home doesn't open a second Budget screen).
    func handleBudgetsAction(_ action: any ViewAction) {
        guard let action = action as? BudgetsActions else { return }
        switch action {
        case .editPlan, .createPlan:
            presentedSheet = .budgetEditor
        case .openBudget:
            selectedTab = .budget
        case .addCategories, .closeEditor:
            break
        }
    }

    /// Holding the middle tab bar "+", or its accessibility action.
    func handleVoiceInputHold() {
        analytics.track(.voiceInputStarted)
        deps.featureTipEvents.report(.voiceInputOpened)
        presentedSheet = .voice(destination: .record)
    }
}

// MARK: - Launch tab

extension AppTab {
    /// The value `UserDefaultsKey.selectedTab` stores for this tab; nil for the + slot, which is
    /// never stored.
    var storedRawValue: String? {
        self == .add ? nil : rawValue
    }

    /// The tab the app opens on.
    ///
    /// The stored one; Home on the first launch (nothing stored), for a value this build doesn't know (a
    /// later build's tab) and for the + slot.
    static func launchTab(storedRawValue: String?) -> AppTab {
        guard let storedRawValue, let tab = AppTab(rawValue: storedRawValue), tab != .add else {
            return .home
        }
        return tab
    }
}

// MARK: - Notification taps

private extension MainTabView {
    var notificationPresentation: NotificationTapNavigator.Presentation {
        NotificationTapNavigator.Presentation(selectedTab: selectedTab, sheet: presentedSheet)
    }

    func applyNotificationPresentation(_ presentation: NotificationTapNavigator.Presentation) {
        selectedTab = presentation.selectedTab
        presentedSheet = presentation.sheet
        if presentation.showsUnavailableToast {
            toast = Toast(message: Strings.Common.transactionOpenFailed, icon: Icons.Transactions.loadFailed)
        }
    }
}

// MARK: - Incoming files

private extension MainTabView {
    /// Shows the incoming-file sheet in place of Settings or nothing, but waits while a form with
    /// unsaved input is open.
    func updateIncomingFileSheet(isActive: Bool) {
        switch SheetDestination.changeForIncomingFile(isActive: isActive, presented: presentedSheet) {
        case .keep: break
        case .present(let destination): presentedSheet = destination
        case .dismiss: presentedSheet = nil
        }
    }
}
