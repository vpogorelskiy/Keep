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
                        ForEach(TransactionRowAction.leading(isDraft: viewModel.isDraftSection)) { action in
                            swipeButton(action, rowId: rowViewModel.id)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: viewModel.isDraftSection) {
                        ForEach(trailingActions(rowViewModel)) { action in
                            swipeButton(action, rowId: rowViewModel.id)
                        }
                    }
                    .longPressMenu { menu(for: rowViewModel) }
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
}

// MARK: - Private Methods

private extension TransactionSectionView {
    func trailingActions(_ rowViewModel: TransactionRowViewModel) -> [TransactionRowAction] {
        TransactionRowAction.trailing(
            isDraft: viewModel.isDraftSection,
            isRecurringDraft: rowViewModel.isRecurringDraft
        )
    }

    @ViewBuilder
    func swipeButton(_ action: TransactionRowAction, rowId: String) -> some View {
        let button = Button(role: action.isDestructive ? .destructive : nil) {
            actionHandler.handle(action.viewAction(rowId: rowId))
        } label: {
            Group {
                if let icon = action.swipeIcon {
                    Image(icon: icon)
                } else {
                    Text(action.title)
                }
            }
            .swipeLabelAccessibilityIdentifier(action.accessibilityIdentifier)
        }
        .accessibilityLabel(action.title)
        .optionalAccessibilityIdentifier(action.accessibilityIdentifier)
        if let tint = action.tint {
            button.tint(tint)
        } else {
            button
        }
    }

    /// The swipes' actions, the destructive one last.
    func menu(for rowViewModel: TransactionRowViewModel) -> some View {
        let actions = TransactionRowAction.leading(isDraft: viewModel.isDraftSection) + trailingActions(rowViewModel).reversed()
        return ForEach(actions) { action in
            Button(role: action.isDestructive ? .destructive : nil) {
                actionHandler.handle(action.viewAction(rowId: rowViewModel.id))
            } label: {
                Label(action.title, icon: action.menuIcon)
            }
        }
    }

    func open(_ rowViewModel: TransactionRowViewModel) {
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
    func cardShape(isFirst: Bool, isLast: Bool) -> UnevenRoundedRectangle {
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
