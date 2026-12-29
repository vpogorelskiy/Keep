import AccountsApi
import Analytics
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import SwiftUI

/// The accounts list.
///
/// It shows a net worth card, then the accounts grouped by the Group-by menu's choice with each group's
/// subtotal, and an "Add Account" card at the end (the only item when there are no accounts). A row swipes
/// left to delete and right to become the default; tapping it opens the account's edit form.
///
/// In selection mode (the account picker inside the transaction, favorite and recurring-rule forms) tapping a
/// row selects the account instead, and neither the net worth card nor the Group-by menu shows.
public struct AccountsScreen: View {
    // MARK: - Constructors

    /// - Parameters:
    ///   - mode: `.management` (the default) for Settings › Manage › Accounts and Home's Balance
    ///     card; `.selection` for the account picker inside the transaction/favorite forms.
    ///   - viewModel: the first one is kept across re-renders.
    public init(
        mode: AccountsListMode = .management,
        viewModel: AccountsViewModel
    ) {
        self.mode = mode
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - UI Structure

    public var body: some View {
        accountsContent
            .background(AppColors.Background.grouped)
            .navigationTitle(Strings.Accounts.title)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if showsGroupingMenu {
                        groupingMenu
                    }
                }
            }
            .alert(
                Strings.Accounts.deleteAccountAlertTitle(accountName: accountPendingDeletion?.name ?? ""),
                isPresented: Binding(
                    get: { accountPendingDeletion != nil },
                    set: { if !$0 { accountPendingDeletion = nil } }
                )
            ) {
                Button(Strings.Common.cancel, role: .cancel) {}
                Button(Strings.Common.delete, role: .destructive) {
                    analytics.track(.alertActionTapped(alertId: "delete_account", action: .delete))
                    let id = accountPendingDeletion?.id
                    accountPendingDeletion = nil
                    if let id {
                        Task { await viewModel.deleteAccount(id: id) }
                    }
                }
            } message: {
                Text(Strings.Accounts.deleteAccountAlertMessage)
            }
            .alert(
                Strings.Common.error,
                isPresented: Binding(
                    get: { viewModel.accountDeletionError != nil },
                    set: { if !$0 { viewModel.clearAccountDeletionError() } }
                )
            ) {
                Button(Strings.Common.close, role: .cancel) {
                    analytics.track(.alertActionTapped(alertId: "account_delete_error", action: .cancel))
                    viewModel.clearAccountDeletionError()
                }
            } message: {
                Text(viewModel.accountDeletionError ?? "")
            }
            .task(id: viewModel.observationId) {
                await viewModel.observe()
            }
            .trackScreen(.accountsList)
    }

    @ViewBuilder private var accountsContent: some View {
        switch viewModel.state {
        case .idle, .loading:
            LoadingView(message: Strings.Accounts.loading)

        case .loaded(let accounts):
            accountsList(isEmpty: accounts.isEmpty)

        case .error(let message):
            ErrorView(message: message, retry: viewModel.refresh)
        }
    }

    /// The "Add Account" card at the end of the list; the only item when there are no accounts.
    private var addAccountRow: some View {
        Button {
            actionHandler.handle(AccountsActions.addAccount)
        } label: {
            FormRow(
                Strings.Common.addAccount,
                icon: Icons.Accounts.add,
                titleColor: AppColors.accent,
                accessory: .none
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.Accounts.addAccountRow)
    }

    /// "…": how the list groups its sections. Menus draw a checkmark on the toggle that's on (the
    /// Favorites layout menu does the same).
    private var groupingMenu: some View {
        Menu {
            Section(Strings.Accounts.groupBy) {
                ForEach(AccountsGrouping.allCases, id: \.rawValue) { grouping in
                    Toggle(isOn: Binding(
                        get: { viewModel.grouping == grouping },
                        set: { if $0 { select(grouping) } }
                    )) {
                        Text(grouping.title)
                    }
                }
            }
        } label: {
            Image(icon: Icons.Accounts.groupingMenu)
                .foregroundStyle(AppColors.Text.primary)
        }
        .accessibilityLabel(Strings.Accounts.groupingMenu)
        .accessibilityIdentifier(UITestIdentifiers.Accounts.menuButton)
    }

    // MARK: - Private Variables

    @State private var viewModel: AccountsViewModel
    @State private var accountPendingDeletion: Account?
    private let mode: AccountsListMode
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.analyticsService)
    private var analytics

    // MARK: - Constants

    private enum Constants {
        /// A little longer than the list's swipe-close animation.
        static let swipeCloseDelay: Duration = .milliseconds(400)
        // TODO(KEEP-146): offer adding, deleting and the default account on Android with their screens.
        #if os(Android)
        static let offersManagement = false
        #else
        static let offersManagement = true
        #endif
    }
}

// MARK: - Private Methods

private extension AccountsScreen {
    /// The menu sits on the management list only, and hides while there is nothing to group.
    var showsGroupingMenu: Bool {
        mode == .management && !viewModel.state.accounts.isEmpty
    }

    /// Chooses the grouping; the list re-groups animated, under the closing menu.
    func select(_ grouping: AccountsGrouping) {
        withAnimation {
            viewModel.setGrouping(grouping)
        }
    }

    func accountsList(isEmpty: Bool) -> some View {
        List {
            if !isEmpty, let summary = viewModel.summary {
                if mode == .management {
                    Section {
                        netWorthCard(summary)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }

                ForEach(summary.groups) { group in
                    groupSection(group, currencyCode: summary.currencyCode)
                }
            }

            if Constants.offersManagement {
                Section {
                    addAccountRow
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(AppColors.Background.surface)
                }
            }
        }
        .listStyle(.insetGrouped)
        .sectionSpacing(Spacing.md)
        .scrollContentBackground(.hidden)
        .contentMargins(.top, Spacing.xs, for: .scrollContent)
        .accessibilityIdentifier(UITestIdentifiers.Accounts.list)
    }

    func netWorthCard(_ summary: AccountsSummary) -> some View {
        SummaryCard(
            caption: Strings.Accounts.netWorth,
            amount: format(summary.netWorth, currencyCode: summary.currencyCode),
            kind: .balance(isNegative: summary.netWorth < 0),
            details: [
                SummaryCard.Detail(
                    label: Strings.Accounts.assets,
                    amount: format(summary.assets, currencyCode: summary.currencyCode),
                    kind: .balance(isNegative: false)
                ),
                SummaryCard.Detail(
                    label: Strings.Accounts.liabilities,
                    amount: format(summary.liabilities, currencyCode: summary.currencyCode),
                    kind: .balance(isNegative: summary.liabilities < 0)
                )
            ]
        )
        .accessibilityIdentifier(UITestIdentifiers.Accounts.netWorthCard)
    }

    func groupSection(_ group: AccountGroup, currencyCode: String) -> some View {
        Section {
            ForEach(Array(group.accounts.enumerated()), id: \.element.id) { index, account in
                accountRow(account, showsSeparator: index < group.accounts.count - 1)
            }
        } header: {
            SectionHeader(
                group.title,
                trailing: MoneyFormatting.signedText(
                    format(group.subtotal, currencyCode: currencyCode),
                    kind: .balance(isNegative: group.subtotal < 0)
                )
            )
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: Spacing.xs, trailing: 0))
        }
    }

    func accountRow(_ account: Account, showsSeparator: Bool) -> some View {
        AccountRow(
            account: account,
            isDefault: viewModel.defaultAccountId == account.id,
            showsSeparator: showsSeparator
        )
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(AppColors.Background.surface)
        .accessibilityIdentifier(UITestIdentifiers.Accounts.row(name: account.name))
        .accessibilityAddTraits(.isButton)
        .onTapGesture {
            if mode == .management {
                actionHandler.handle(AccountsActions.editAccount(id: account.id))
            } else {
                actionHandler.handle(AccountsActions.selectAccount(id: account.id))
            }
        }
        .swipeActions(edge: .leading) {
            if Constants.offersManagement, viewModel.defaultAccountId != account.id {
                Button {
                    analytics.track(.rowTapped(entityType: .account))
                    setDefaultAfterSwipeCloses(account)
                } label: {
                    Label(Strings.Accounts.setAsDefault, icon: Icons.Accounts.setDefault)
                }
                .tint(AppColors.accent)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if Constants.offersManagement {
                Button(role: .destructive) {
                    accountPendingDeletion = account
                } label: {
                    Image(icon: Icons.Accounts.swipeDelete)
                }
                .accessibilityLabel(Strings.Common.delete)
                .accessibilityIdentifier(UITestIdentifiers.Accounts.swipeDelete)
            }
        }
    }

    /// Makes `account` the default once the leading swipe has closed, then moves its row to the top of
    /// its section, animated. Moving the row while its swipe actions are still closing makes the list drop
    /// the row: it disappears and comes back only later (reproduced on device and simulator).
    /// The change is local and synchronous (`UserDefaults`), so nothing can fail or needs a rollback.
    func setDefaultAfterSwipeCloses(_ account: Account) {
        Task { @MainActor in
            // Only `CancellationError` can end the sleep early; the default is set either way.
            try? await Task.sleep(for: Constants.swipeCloseDelay)
            withAnimation {
                viewModel.setDefaultAccount(id: account.id)
            }
        }
    }

    /// Formats without a sign; `MoneyKind` adds it.
    func format(_ amount: Decimal, currencyCode: String) -> String {
        CurrencyFormatter.format(amount: amount.magnitude, currencyCode: currencyCode)
    }
}
