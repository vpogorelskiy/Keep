import Assets
import CoreDomain
import CoreUI
import SwiftUI

// MARK: - Transaction Section View

struct TransactionSectionView: View {
    
    enum Action: ViewAction {
        case editTransaction(id: String)
        case editGroupTransaction(id: String)
        case addFavorite(transactionId: String)
        case copyTransaction(id: String)
        case deleteTransaction(id: String)
        case confirmDraft(id: String)
        /// A row in the drafts section: drafts are stored apart from transactions (ADR 0037), so they
        /// open in the draft form, not the transaction one. `deleteTransaction` on a draft deletes it
        /// (a recurring draft's "Skip" skips its occurrence).
        case editDraft(id: String)

        public var id: String {
            switch self {
            case .editTransaction(let id): return "transactionEdit-\(id)"
            case .editGroupTransaction(let id): return "transactionEditGroup-\(id)"
            case .addFavorite(let id): return "transactionAddFavorite-\(id)"
            case .copyTransaction(let id): return "transactionCopy-\(id)"
            case .deleteTransaction(let id): return "transactionDelete-\(id)"
            case .confirmDraft(let id): return "transactionConfirmDraft-\(id)"
            case .editDraft(let id): return "transactionEditDraft-\(id)"
            }
        }
    }
    
    // MARK: - Public Variables

    @Environment(\.actionHandler) var actionHandler

    let viewModel: TransactionSectionViewModel

    // MARK: - Public Methods

    var body: some View {
        Section {
            ForEach(Array(viewModel.rowViewModels.enumerated()), id: \.element.id) { index, rowViewModel in
                let isLast = index == viewModel.rowViewModels.count - 1
                TransactionListRow(viewModel: rowViewModel, showsSeparator: !isLast)
                    .background(AppColors.Background.surface, in: cardShape(isFirst: index == 0, isLast: isLast))
                    .contentShape(Rectangle())
                    // Simultaneous: the list cell's own recognizers would otherwise swallow a plain
                    // tap gesture. A Button would work for taps but blocks the leading swipe.
                    .simultaneousGesture(TapGesture().onEnded { open(rowViewModel) })
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { open(rowViewModel) }
                    .accessibilityIdentifier(UITestIdentifiers.Transactions.row(amount: rowViewModel.amount.magnitude.plainString()))
                    // Drafts: a full swipe right confirms, a full swipe left deletes.
                    .swipeActions(edge: .leading, allowsFullSwipe: viewModel.isDraftSection) {
                        if viewModel.isDraftSection {
                            Button {
                                actionHandler.handle(Action.confirmDraft(id: rowViewModel.id))
                            } label: {
                                Image(systemName: Icons.Transactions.swipeConfirm)
                            }
                            .tint(AppColors.accent)
                            .accessibilityLabel(Strings.Common.confirm)
                        } else {
                            // Not for drafts: the favorite form reads saved transactions only (ADR 0037).
                            Button {
                                actionHandler.handle(Action.addFavorite(transactionId: rowViewModel.id))
                            } label: {
                                Image(systemName: Icons.Transactions.swipeFavorite)
                            }
                            .tint(AppColors.accent)
                            .accessibilityLabel(Strings.Transactions.swipeFavorite)
                            .accessibilityIdentifier(UITestIdentifiers.Transactions.swipeFavorite)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: viewModel.isDraftSection) {
                        if rowViewModel.isRecurringDraft {
                            // Deleting a recurring draft skips that occurrence: it isn't made again.
                            Button(role: .destructive) {
                                actionHandler.handle(Action.deleteTransaction(id: rowViewModel.id))
                            } label: {
                                Text(Strings.Transactions.draftSkip)
                            }
                            .accessibilityIdentifier(UITestIdentifiers.Transactions.swipeSkip)
                        } else {
                            Button(role: .destructive) {
                                actionHandler.handle(Action.deleteTransaction(id: rowViewModel.id))
                            } label: {
                                Image(systemName: Icons.Transactions.swipeDelete)
                            }
                            .accessibilityLabel(Strings.Common.delete)
                        }

                        if !viewModel.isDraftSection {
                            Button {
                                actionHandler.handle(Action.copyTransaction(id: rowViewModel.id))
                            } label: {
                                Image(systemName: Icons.Transactions.swipeCopy)
                            }
                            .tint(AppColors.Text.secondary)
                            .accessibilityLabel(Strings.Transactions.swipeCopy)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: Spacing.md, bottom: 0, trailing: Spacing.md))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
        } header: {
            // Pinned while the section scrolls (plain list); the opaque background hides rows under it.
            SectionHeader(
                viewModel.formattedDate,
                trailing: viewModel.isDraftSection ? nil : viewModel.formattedDayTotal
            )
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Spacing.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.Background.grouped)
            .listRowInsets(EdgeInsets())
        }
        .listSectionSeparator(.hidden)
    }

    // MARK: - Private Methods

    private func open(_ rowViewModel: TransactionRowViewModel) {
        if viewModel.isDraftSection {
            actionHandler.handle(Action.editDraft(id: rowViewModel.id))
        } else if let groupId = rowViewModel.groupId {
            // A split row, or a part shown on its own (category drill-down): edit the whole split.
            actionHandler.handle(Action.editGroupTransaction(id: groupId))
        } else {
            actionHandler.handle(Action.editTransaction(id: rowViewModel.id))
        }
    }

    /// The rows of a day form one card: the first row rounds the top corners, the last the bottom.
    private func cardShape(isFirst: Bool, isLast: Bool) -> UnevenRoundedRectangle {
        let top = isFirst ? CornerRadius.card : 0
        let bottom = isLast ? CornerRadius.card : 0
        return UnevenRoundedRectangle(
            topLeadingRadius: top,
            bottomLeadingRadius: bottom,
            bottomTrailingRadius: bottom,
            topTrailingRadius: top,
            style: .continuous
        )
    }
}

// MARK: - Preview

#if !KEEP_ANDROID
#Preview {
    let expenseTransaction = CoreDomain.Transaction(
        id: "1",
        type: .expense,
        fromAmount: 45.99,
        fromAccountId: "acc-1",
        description: "Coffee & snacks",
        date: Date()
    )
    let incomeTransaction = CoreDomain.Transaction(
        id: "2",
        type: .income,
        fromAmount: 2500.00,
        fromAccountId: "acc-1",
        date: Date()
    )
    let transferTransaction = CoreDomain.Transaction(
        id: "3",
        type: .transfer,
        fromAmount: 200.00,
        fromAccountId: "acc-1",
        toAccountId: "acc-2",
        date: Date()
    )

    let rows: [TransactionRowViewModel] = [
        TransactionRowViewModel(
            transaction: expenseTransaction,
            currencyCode: "USD",
            accountName: "Chase",
            categoryName: "Food & Drink",
            categoryIcon: "cup.and.saucer.fill"
        ),
        TransactionRowViewModel(
            transaction: incomeTransaction,
            currencyCode: "USD",
            accountName: "Chase",
            categoryName: "Salary",
            categoryIcon: "dollarsign.circle.fill"
        ),
        TransactionRowViewModel(
            transaction: transferTransaction,
            currencyCode: "USD",
            accountName: "Chase → Savings",
            categoryName: nil,
            categoryIcon: nil
        )
    ]

    let sectionViewModel = TransactionSectionViewModel(
        date: Date(),
        rowViewModels: rows,
        totalAmount: -45.99,
        currencyCode: "USD",
        formatDay: { $0.formatted(date: .abbreviated, time: .omitted) }
    )

    List {
        TransactionSectionView(viewModel: sectionViewModel)
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(AppColors.Background.grouped)
}
#endif
