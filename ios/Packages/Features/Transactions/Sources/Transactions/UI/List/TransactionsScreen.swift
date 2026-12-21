import Analytics
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
#if DEBUG && !KEEP_ANDROID
import PreviewMocks
#endif
import RecurringApi
import SwiftUI
import TransactionsApi

/// The transactions of a period: period switcher, summary card and day sections.
///
/// The summary card collapses into a two-line navigation title (period and total) as it scrolls
/// under the navigation bar. Search filters the current period live from a bar above the keyboard;
/// while it is open the tab bar is hidden and the summary shows the result count.
public struct TransactionsScreen: View {
    // MARK: - Public Variables

    @Environment(\.actionHandler) var actionHandler

    // MARK: - Constructors

    /// Parents rebuild this view whenever they re-render (presenting a sheet, hiding the tab bar). The
    /// screen keeps the first view model, with its list, period and search state, so the model's `init`
    /// only stores values.
    public init(viewModel: TransactionsViewModel) {
        _viewModel = State(wrappedValue: viewModel)
    }

    // MARK: - Public Methods

    public var body: some View {
        ScrollViewReader { proxy in
            transactionsList
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        TransactionsNavigationTitle(
                            dateSwitcherViewModel: viewModel.dateSwitcherViewModel,
                            tracker: collapseTracker,
                            title: Strings.Common.transactionsTitle,
                            total: summaryTotal.signedText,
                            isSearchActive: viewModel.isSearchActive
                        ) {
                            withAnimation { proxy.scrollTo(Constants.topRowID, anchor: .top) }
                        }
                    }
                    if !viewModel.isSearchActive {
                        ToolbarItem(placement: .topBarTrailing) {
                            // A plain button: the toolbar already draws the glass circle.
                            Button {
                                withAnimation { viewModel.startSearch() }
                            } label: {
                                Image(systemName: Icons.Transactions.search)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(AppColors.Text.primary)
                            }
                            .accessibilityLabel(Strings.Transactions.searchButton)
                            .accessibilityIdentifier(UITestIdentifiers.Transactions.searchButton)
                        }
                    }
                }
        }
        .background(AppColors.Background.grouped)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if viewModel.isSearchActive {
                searchBar
            }
        }
        .tabBarHidden(viewModel.isSearchActive)
        .task {
            await viewModel.activate()
        }
        .task(id: announcementKey) {
            await announceResultCount()
        }
        .actionHandler { someAction in
            guard let action = someAction as? TransactionSectionView.Action else { return }

            switch action {
            case .editTransaction(id: let id):
                actionHandler.handle(TransactionsNavigationActions.editTransaction(id: id))
            case .editGroupTransaction(id: let id):
                actionHandler.handle(TransactionsNavigationActions.editGroupTransaction(id: id))
            case .addFavorite(transactionId: let id):
                actionHandler.handle(TransactionsNavigationActions.addFavorite(transactionId: id))
            case .copyTransaction(id: let id):
                actionHandler.handle(TransactionsNavigationActions.copyTransaction(id: id))
            case .deleteTransaction(id: let id):
                viewModel.deleteTransaction(id: id)
            case .editDraft(id: let id):
                actionHandler.handle(TransactionsNavigationActions.editDraft(id: id))
            case .confirmDraft(id: let id):
                Task { @MainActor in
                    let result = await viewModel.confirmDraft(id: id)
                    if case .needsEditing(let editId) = result {
                        actionHandler.handle(TransactionsNavigationActions.editDraft(id: editId))
                    }
                }
            }
        }
        .trackScreen(.transactionsList)
    }

    // MARK: - Private Variables

    @State private var viewModel: TransactionsViewModel
    @FocusState private var isSearchFieldFocused: Bool
    /// Scroll measurements for the collapsing title. Held, not observed: the screen doesn't
    /// re-render while scrolling; only the title (which observes it) does.
    @State private var collapseTracker = CollapseTracker()

    // MARK: - Transactions List

    private var transactionsList: some View {
        List {
            header
                .id(Constants.topRowID)
                .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.md, bottom: 0, trailing: Spacing.md))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .onAppear { collapseTracker.isHeaderVisible = true }
                .onDisappear { collapseTracker.isHeaderVisible = false }

            listContent
        }
        .accessibilityIdentifier(UITestIdentifiers.Transactions.list)
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .contentMargins(.bottom, Spacing.md, for: .scrollContent)
        .modifier(ScrollOffsetReader { collapseTracker.scrollOffset = $0 })
    }

    private var header: some View {
        VStack(spacing: Spacing.md) {
            TransactionsPeriodSwitcher(viewModel: viewModel.dateSwitcherViewModel)
            summaryCard
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named(Constants.headerCoordinateSpace))
                } action: { newValue in
                    collapseTracker.cardFrame = newValue
                }
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .global).minY
                } action: { newValue in
                    collapseTracker.cardGlobalMinYChanged(newValue)
                }
        }
        .coordinateSpace(name: Constants.headerCoordinateSpace)
    }

    @ViewBuilder
    private var listContent: some View {
        if viewModel.isLoading, viewModel.transactions.isEmpty, viewModel.draftTransactions.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.xl)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        } else if viewModel.hasSearchQuery, viewModel.filteredTransactions.isEmpty {
            ContentUnavailableView.search(text: viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        } else if viewModel.transactions.isEmpty, viewModel.draftSection == nil {
            ContentUnavailableView(Strings.Transactions.emptyTitle, systemImage: Icons.Transactions.emptyState)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        } else {
            if let draftSection = viewModel.draftSection {
                TransactionSectionView(viewModel: draftSection)
            }
            ForEach(viewModel.sections) { sectionViewModel in
                TransactionSectionView(viewModel: sectionViewModel)
            }
        }
    }

    // MARK: - Summary

    /// The period total with Income and Expenses.
    ///
    /// While searching it shows the result count and the matching transactions' total instead. It has
    /// no date, because the period switcher above already shows it.
    private var summaryCard: some View {
        let total = summaryTotal
        return Group {
            if viewModel.hasSearchQuery {
                SummaryCard(
                    caption: Strings.Transactions.searchResults(viewModel.searchResultCount),
                    amount: total.magnitude,
                    kind: total.kind
                )
            } else {
                SummaryCard(
                    caption: Strings.Common.total,
                    amount: total.magnitude,
                    kind: total.kind,
                    amountStyle: .hero,
                    details: [
                        SummaryCard.Detail(
                            label: Strings.Transactions.summaryIncome,
                            amount: format(viewModel.incomeAmount),
                            kind: .income,
                            systemImage: Icons.Transactions.summaryIncome
                        ),
                        SummaryCard.Detail(
                            label: Strings.Transactions.summaryExpenses,
                            amount: format(viewModel.expensesAmount),
                            kind: .expense,
                            systemImage: Icons.Transactions.summaryExpenses
                        )
                    ]
                )
            }
        }
        .accessibilityIdentifier(UITestIdentifiers.Transactions.summaryCard)
    }

    /// The net total: "−" when money went out, no sign otherwise; red is kept for real problems.
    private var summaryTotal: (magnitude: String, kind: MoneyKind, signedText: String) {
        let net = viewModel.netAmount
        let kind: MoneyKind = net < .zero ? .expense : .balance(isNegative: false)
        let magnitude = format(net)
        return (magnitude, kind, MoneyFormatting.signedText(magnitude, kind: kind))
    }

    private func format(_ amount: Amount) -> String {
        CurrencyFormatter.format(amount: amount.magnitude.decimal, currencyCode: viewModel.summaryCurrencyCode)
    }

    // MARK: - Search

    private var searchBar: some View {
        BottomSearchBar(
            text: Bindable(viewModel).searchQuery,
            placeholder: Strings.Transactions.searchPlaceholder,
            clearLabel: Strings.Transactions.searchClear,
            closeLabel: Strings.Transactions.searchClose,
            isFocused: $isSearchFieldFocused,
            identifiers: BottomSearchBar.Identifiers(
                field: UITestIdentifiers.Transactions.searchField,
                clear: UITestIdentifiers.Transactions.searchClearButton,
                close: UITestIdentifiers.Transactions.searchCloseButton
            )
        ) {
            isSearchFieldFocused = false
            withAnimation { viewModel.endSearch() }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.xs)
        .onAppear { isSearchFieldFocused = true }
    }

    /// Changes whenever the result count VoiceOver should hear changes.
    private var announcementKey: String {
        viewModel.hasSearchQuery ? "\(viewModel.searchQuery)|\(viewModel.searchResultCount)" : ""
    }

    /// Announces "5 results" once typing pauses, so VoiceOver doesn't read every keystroke.
    private func announceResultCount() async {
        guard viewModel.hasSearchQuery else { return }
        try? await Task.sleep(for: Constants.announcementDelay)
        guard !Task.isCancelled else { return }
#if !os(Android)
        AccessibilityNotification.Announcement(
            Strings.Transactions.searchResults(viewModel.searchResultCount)
        ).post()
#endif
    }

    // MARK: - Constants

    private enum Constants {
        static let topRowID = "transactions.top"
        static let headerCoordinateSpace = "transactions.header"
        static let announcementDelay: Duration = .milliseconds(600)
    }
}

#if DEBUG && !KEEP_ANDROID
// MARK: - Previews

private final class PreviewGetTransactionsUseCase: GetTransactionsUseCase, @unchecked Sendable {
    let transactions: [CoreDomain.Transaction]
    init(_ transactions: [CoreDomain.Transaction]) { self.transactions = transactions }
    func execute(predicates: [TransactionPredicate]) async throws -> [CoreDomain.Transaction] {
        transactions.filter { transaction in
            predicates.allSatisfy { $0.matches(transaction) }
        }
    }
    func execute(ids: [String]) async throws -> [CoreDomain.Transaction] {
        let set = Set(ids)
        return transactions.filter { set.contains($0.id) }
    }
}

private final class PreviewDeleteTransactionUseCase: DeleteTransactionUseCase {
    func execute(id: String) async throws {}
    func execute(groupId: String) async throws {}
}

private final class PreviewUpdateTransactionUseCase: UpdateTransactionUseCase {
    func execute(transaction: CoreDomain.Transaction) async throws {}
}

private struct PreviewGetRecurringRulesUseCase: GetRecurringRulesUseCase {
    func execute() async throws -> RecurringRuleList { .empty }
    func execute(id: String) async throws -> RecurringRule? { nil }
}

@MainActor
private func makeViewModel(transactions: [CoreDomain.Transaction] = PreviewData.transactions) -> TransactionsViewModel {
    Container.shared.userDefaultsStorage.register { MockUserDefaultsStorage(defaultCurrencyId: "USD") }
    Container.shared.getTransactionsUseCase.register { PreviewGetTransactionsUseCase(transactions) }
    Container.shared.deleteTransactionUseCase.register { PreviewDeleteTransactionUseCase() }
    Container.shared.updateTransactionUseCase.register { PreviewUpdateTransactionUseCase() }

    return TransactionsViewModel(
        getCategoriesUseCase: MockGetCategoriesUseCase(categories: PreviewData.categories),
        getAccountsUseCase: MockGetAccountsUseCase(accounts: PreviewData.accounts),
        getCurrenciesUseCase: MockGetCurrenciesUseCase(currencies: PreviewData.currencies),
        getRecurringRulesUseCase: PreviewGetRecurringRulesUseCase()
    )
}

#if !KEEP_ANDROID
#Preview("With Transactions") {
    NavigationStack {
        TransactionsScreen(viewModel: makeViewModel())
            .navigationTitle(Strings.Common.transactionsTitle)
            .navigationBarTitleDisplayMode(.inline)
    }
}
#endif

#if !KEEP_ANDROID
#Preview("Empty State") {
    NavigationStack {
        TransactionsScreen(viewModel: makeViewModel(transactions: []))
            .navigationTitle(Strings.Common.transactionsTitle)
            .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
#endif
