import Analytics
import Assets
import Budgets
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import Overview
import RecurringApi
import SharedAccess
import SharedAccessApi
import SwiftUI
import Transactions
import TransactionsApi

/// The tabs of the bar. `.add` is never selected: tapping it opens a sheet over the current tab.
enum AppTab: String, Hashable {
    case home
    case transactions
    case add
    case budget
    case overview
}

/// The tab bar with the sheets it presents: Android's counterpart of AppUI's `MainTabView`.
///
/// Each tab has its own `NavigationStack` (`AndroidTabScreen`), and Settings covers them all (`SettingsFlow`).
struct MainTabView: View {
    // MARK: - Constructors

    init() {
        let components = Calendar.current.dateComponents([.month, .year], from: Date())
        _transactions = State(wrappedValue: TransactionsViewModel(
            deps: AndroidTransactionsListDeps(),
            initialSelectedPeriod: .month(components.month ?? 1, year: components.year ?? 2026)
        ))
        _selectedTab = State(initialValue: Self.launchTab(
            storedRawValue: Container.shared.userDefaultsStorage().selectedTab
        ))
    }

    // MARK: - UI Structure

    var body: some View {
        ZStack(alignment: .bottom) {
            // Screens keep amounts and month names as text, so a new language or region rebuilds them. The tab
            // choice and an open form are kept here, above the rebuilt views.
            tabView
                .id(formattingRevision)
            // Search hides the tab bar, and the button goes with it.
            if !(selectedTab == .transactions && transactions.isSearchActive) {
                addButton
            }
            // The toast's space: SkipUI gives an overlay no more height than the view under it has.
            Color.clear
                .frame(height: Constants.toastAreaHeight)
                .toast($toast)
                .padding(.bottom, Constants.navigationBarHeight)
            if recovery.isShowing {
                Container.shared.sharedAccessViewsFactory().buildDocumentRecoveryScreen()
            }
            Container.shared.sharedAccessViewsFactory().buildDocumentOpeningOverlay()
        }
        .environment(\.settingsNavigationHandler, settingsHandler)
        .environment(\.toastPresenter, ToastPresenter { toast = $0 })
        .environmentCalendar(Container.shared.appCalendar().calendar)
        // SkipUI's default cuts a line without "…"; SwiftUI's is a tail ellipsis.
        .environment(\.truncationMode, .tail)
        .sheet(item: $presentedForm) { presented in
            TransactionFormSheet(form: presented.form)
                .trackSheetDismissal(presented.analyticsScreen)
                // A tapped reminder can replace an open form. Without this the sheet keeps the state of the first one.
                .id(presented.id)
                .sheetEdgeBackground()
        }
        .sheet(item: $presentedFavoriteForm) { presented in
            FavoriteFormSheet(presented: presented)
                .trackSheetDismissal(presented.analyticsScreen)
                .sheetEdgeBackground()
        }
        .sheet(isPresented: $isVoiceInputPresented) {
            VoiceCaptureSheetHost(onResult: openVoiceResult)
                .trackSheetDismissal(.voiceInput)
                .sheetEdgeBackground()
        }
        .fullScreenCover(isPresented: $isSettingsPresented) {
            // Its screens are sheets on iOS, and full screens here (design/android.md).
            SettingsFlow()
                .trackSheetDismissal(.settings)
                .fullScreenBackground()
        }
        .sheet(isPresented: $isIncomingFilePresented, onDismiss: incomingFileSheetDidClose) {
            Container.shared.sharedAccessViewsFactory().buildIncomingFileSheet()
                .trackSheetDismissal(.incomingFile)
        }
        .alert(
            Strings.Common.documentOpenFailedTitle,
            isPresented: isShowingOpenError,
            presenting: incomingFiles.openError
        ) { _ in
            Button(Strings.Common.ok, role: .cancel) {}
        } message: { error in
            Text(error.alertMessage)
        }
        .onChange(of: recovery.isShowing, initial: true) { _, isShowing in
            if isShowing {
                closeEverythingPresented()
            } else {
                recovery.screenClosed()
            }
        }
        .onChange(of: incomingFiles.isActive, initial: true) { _, isActive in
            if isActive {
                // The file was picked in Settings, and one presentation shows at a time.
                isSettingsPresented = false
                presentedForm = nil
                presentedFavoriteForm = nil
                isVoiceInputPresented = false
            }
            isIncomingFilePresented = isActive
        }
        .onChange(of: incomingFiles.pendingUpToDateSpaceName, initial: true) { _, spaceName in
            guard let spaceName else { return }
            isSettingsPresented = false
            toast = Toast(message: ShellStrings.spaceUpToDate(spaceName), icon: Icons.Settings.toastDone)
            incomingFiles.clearPendingUpToDateSpaceName()
        }
        .onChange(of: reminderTaps.targetToOpen, initial: true) { _, target in
            guard let target else { return }
            reminderTaps.targetOpened()
            open(target)
        }
        // Outside the sheets, so their navigation bars get it too.
        .centeredTopBarTitles()
        .task {
            for await _ in NotificationCenter.default.events(named: NSLocale.currentLocaleDidChangeNotification) {
                formattingRevision += 1
            }
        }
        .task {
            for await _ in settingsHandler.openSettingsRequests() {
                isSettingsPresented = true
            }
        }
        .onChange(of: selectedTab) { _, tab in
            Container.shared.userDefaultsStorage().selectedTab = tab.rawValue
        }
    }

    private var tabView: some View {
        TabView(selection: tabSelection) {
            HomeTab(
                onOpenBudget: { selectedTab = .budget },
                onAddTransaction: presentAddForm,
                onOpenFavoriteForm: { presentedFavoriteForm = $0 }
            )
            .tag(AppTab.home)
            .tabItem { tabIcon(.home) }

            AndroidTabScreen {
                // The screen draws its own title; a `navigationTitle` would show a second one here.
                TransactionsScreen(viewModel: transactions)
                    .actionHandler { action in
                        guard let action = action as? TransactionsNavigationActions else { return }
                        present(action)
                    }
            }
            .tag(AppTab.transactions)
            .tabItem { tabIcon(.transactions) }

            Color.clear
                .tag(AppTab.add)
                .tabItem { tabIcon(.add) }

            BudgetTab()
                .tag(AppTab.budget)
                .tabItem { tabIcon(.budget) }

            OverviewTab(onTransactionAction: present)
                .tag(AppTab.overview)
                .tabItem { tabIcon(.overview) }
        }
        .tint(AppColors.accent)
        .tabBarAccessibility(
            labels: [
                ShellStrings.home,
                Strings.Common.transactionsTitle,
                nil,
                Strings.Budgets.title,
                Strings.Overview.title
            ],
            identifiers: [
                UITestIdentifiers.TabBar.home,
                UITestIdentifiers.TabBar.transactions,
                nil,
                UITestIdentifiers.TabBar.budget,
                UITestIdentifiers.TabBar.overview
            ]
        )
    }

    /// The + in the middle of the bar: an action, so it is an accent circle and never a selected tab.
    ///
    /// SkipUI's tab items draw only an icon and a label, so it lies over the middle item.
    private var addButton: some View {
        AddButton(
            onTap: { presentAddForm() },
            onHold: startVoiceInput
        )
        .padding(.bottom, Constants.addButtonBottomPadding)
    }

    private func tabIcon(_ tab: AppTab) -> some View {
        Image(icon: icon(for: tab))
            .foregroundStyle(tab == selectedTab ? AppColors.accent : AppColors.Text.secondary)
    }

    // MARK: - Private Variables

    @State private var transactions: TransactionsViewModel
    @State private var selectedTab: AppTab
    @State private var presentedForm: PresentedTransactionForm?
    @State private var presentedFavoriteForm: PresentedFavoriteForm?
    /// A message that outlives the sheet that sent it.
    @State private var toast: Toast?
    @State private var isSettingsPresented = false
    @State private var isVoiceInputPresented = false
    @State private var isIncomingFilePresented = false
    @State private var settingsHandler = SettingsNavigationHandler()
    /// Counts the changes of the language or region that dates and numbers follow.
    @State private var formattingRevision = 0

    private var recovery: any DocumentRecoveryHandling { Container.shared.documentRecoveryViewModel() }
    private var reminderTaps: ReminderTapRouter { Container.shared.reminderTapRouter() }
    private var incomingFiles: IncomingFileCoordinator { Container.shared.incomingFileCoordinator() }

    private var isShowingOpenError: Binding<Bool> {
        Binding(
            get: { incomingFiles.openError != nil },
            set: { if !$0 { incomingFiles.clearOpenError() } }
        )
    }

    // MARK: - Constants

    private enum Constants {
        static var navigationBarHeight: CGFloat { 64 }
        /// Two lines of text at a large font size.
        static var toastAreaHeight: CGFloat { 160 }
        /// Centres the button in the 64 dp navigation bar.
        static var addButtonBottomPadding: CGFloat { 8 }
    }
}

// MARK: - Private Methods

private extension MainTabView {
    /// The recovery screen is taking over: sheets would cover it.
    func closeEverythingPresented() {
        incomingFiles.dismiss()
        isSettingsPresented = false
        presentedForm = nil
        presentedFavoriteForm = nil
        isVoiceInputPresented = false
    }

    /// Swiping the sheet away is a decision too: nothing changes.
    func incomingFileSheetDidClose() {
        if incomingFiles.isActive {
            incomingFiles.dismiss()
        }
    }

    /// The tab used last, Home on the first launch.
    static func launchTab(storedRawValue: String?) -> AppTab {
        guard let storedRawValue, let tab = AppTab(rawValue: storedRawValue), tab != .add else { return .home }
        return tab
    }

    var tabSelection: Binding<AppTab> {
        Binding(
            get: { selectedTab },
            set: { newValue in
                guard newValue != .add else {
                    presentAddForm()
                    return
                }
                selectedTab = newValue
            }
        )
    }

    var forms: TransactionsViewsFactory {
        Container.shared.transactionsViewsFactory()
    }

    /// - Parameter prefill: The values to start with, such as a favorite's; `nil` opens an empty form.
    func presentAddForm(prefill: AddTransactionPrefill? = nil) {
        let form = prefill.map { forms.buildAddTransactionView(prefill: $0) } ?? forms.buildAddTransactionView()
        presentedForm = PresentedTransactionForm(form: form, analyticsScreen: .addTransaction)
    }

    func startVoiceInput() {
        Container.shared.analyticsService().track(.voiceInputStarted)
        isVoiceInputPresented = true
    }

    /// The form takes the voice sheet's place, with what was understood filled in.
    func openVoiceResult(_ prefill: AddTransactionPrefill) {
        isVoiceInputPresented = false
        presentAddForm(prefill: prefill)
    }

    /// Opens a tapped reminder on the Transactions tab, in place of whatever is presented, as on iOS.
    func open(_ target: RecurringReminderTarget) {
        switch target {
        case .draft(let id):
            closeEverythingPresented()
            selectedTab = .transactions
            present(.editDraft(id: id))
        case .transaction(let id):
            closeEverythingPresented()
            selectedTab = .transactions
            present(.editTransaction(id: id))
        case .unavailable:
            toast = Toast(message: Strings.Common.transactionOpenFailed, icon: Icons.Transactions.loadFailed)
        }
    }

    func presentEditForm(
        id: String,
        analyticsScreen: AnalyticsScreen
    ) {
        let form = forms.buildEditTransactionView(transactionId: id)
        presentedForm = PresentedTransactionForm(form: form, analyticsScreen: analyticsScreen)
    }

    func present(_ action: TransactionsNavigationActions) {
        switch action {
        case .editTransaction(let id):
            presentEditForm(id: id, analyticsScreen: .editTransaction)
        case .editGroupTransaction(let id):
            presentEditForm(id: id, analyticsScreen: .editGroupTransaction)
        case .editDraft(let id):
            presentedForm = PresentedTransactionForm(
                form: forms.buildEditDraftTransactionView(transactionId: id),
                analyticsScreen: .editTransaction
            )
        case .copyTransaction(let id):
            presentedForm = PresentedTransactionForm(
                form: forms.buildCopyTransactionView(copyFromTransactionId: id),
                analyticsScreen: .addTransaction
            )
        case .addFavorite(let id):
            presentedFavoriteForm = .fromTransaction(id: id)
        }
    }

    func icon(for tab: AppTab) -> String {
        let isSelected = tab == selectedTab
        switch tab {
        case .home: return isSelected ? Icons.AppUI.Tab.homeSelected : Icons.AppUI.Tab.home
        case .transactions: return isSelected ? Icons.AppUI.Tab.transactionsSelected : Icons.AppUI.Tab.transactions
        case .add: return Icons.AppUI.Tab.add
        case .budget: return isSelected ? Icons.AppUI.Tab.budgetSelected : Icons.AppUI.Tab.budget
        case .overview: return isSelected ? Icons.AppUI.Tab.overviewSelected : Icons.AppUI.Tab.overview
        }
    }
}
