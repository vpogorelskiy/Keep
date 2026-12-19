import Assets
import CoreUI
import Icons
import SwiftUI

/// The "Split by category" rows of Split Transaction, as `List` rows so each can be swiped away.
///
/// They are the category rows, then Assign remaining or the Over-by warning, then Add category.
struct SplitCategoryRows: View {
    // MARK: - Public Variables

    struct Actions {
        let editRow: (String) -> Void
        let deleteRow: (String) -> Void
        let assignRemaining: () -> Void
        let setTotal: () -> Void
        let addCategory: () -> Void
    }

    // MARK: - Constructors

    init(
        split: SplitViewState,
        actions: Actions
    ) {
        self.split = split
        self.actions = actions
    }

    // MARK: - UI Structure

    var body: some View {
        ForEach(split.rows) { row in
            Button {
                actions.editRow(row.id)
            } label: {
                MoneyRow(
                    iconId: row.iconId ?? "",
                    title: row.title,
                    amount: row.amountText,
                    kind: split.kind,
                    on: .raised
                )
            }
            .buttonStyle(.plain)
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) {
                    actions.deleteRow(row.id)
                } label: {
                    Label(Strings.Common.delete, systemImage: Icons.Transactions.swipeDelete)
                }
            }
            .accessibilityIdentifier(UITestIdentifiers.Split.row(name: row.title))
            .splitListRow(isFirst: row.id == split.rows.first?.id, isLast: false)
        }

        balanceRow

        Button(action: actions.addCategory) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: Icons.Transactions.tagAdd)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppColors.accent)
                    .frame(width: Size.iconContainer, height: Size.iconContainer)
                    .background(AppColors.accentSoft, in: Circle())
                Text(Strings.Transactions.splitAddCategory)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.accent)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: Size.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.Split.addCategoryRow)
        .splitListRow(isFirst: split.rows.isEmpty && isBalanced, isLast: true)
    }

    @ViewBuilder private var balanceRow: some View {
        switch split.balance {
        case .balanced:
            EmptyView()
        case .remaining(let amountText):
            Button(action: actions.assignRemaining) {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: Icons.Transactions.assignRemaining)
                        .font(.title3)
                        .foregroundStyle(AppColors.Text.tertiary)
                        .frame(width: Size.iconContainer, height: Size.iconContainer)
                        .background(AppColors.Background.sheet, in: Circle())
                    VStack(alignment: .leading, spacing: Constants.titleSpacing) {
                        Text(Strings.Transactions.splitAssignRemaining)
                            .font(AppFonts.body)
                            .foregroundStyle(AppColors.Text.primary)
                        Text(Strings.Transactions.splitAssignRemainingSubtitle)
                            .font(AppFonts.footnote)
                            .foregroundStyle(AppColors.Text.secondary)
                    }
                    Spacer(minLength: Spacing.xs)
                    Text(MoneyFormatting.signedText(amountText, kind: split.kind))
                        .font(AppFonts.amountRow)
                        .foregroundStyle(AppColors.accent)
                }
                .padding(.horizontal, Spacing.md)
                .frame(minHeight: Size.row)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.Split.assignRemainingRow)
            .splitListRow(isFirst: split.rows.isEmpty, isLast: false)
        case let .over(overByText, newTotalText):
            HStack(spacing: Spacing.sm) {
                Image(systemName: Icons.Transactions.overTotal)
                    .font(.body)
                    .foregroundStyle(AppColors.Money.negative)
                    .frame(width: Size.iconContainer, height: Size.iconContainer)
                    .background(AppColors.Background.sheet, in: Circle())
                VStack(alignment: .leading, spacing: Constants.titleSpacing) {
                    Text(overByText)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Money.negative)
                    Text(newTotalText)
                        .font(AppFonts.footnote)
                        .foregroundStyle(AppColors.Text.secondary)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: Spacing.xs)
                ChipButton(Strings.Transactions.splitSetTotal, kind: .tag, isSelected: true, on: .raised, action: actions.setTotal)
                    .accessibilityIdentifier(UITestIdentifiers.Split.setTotalButton)
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: Size.row)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Split.overRow)
            .splitListRow(isFirst: split.rows.isEmpty, isLast: false)
        }
    }

    // MARK: - Private Variables

    private let split: SplitViewState
    private let actions: Actions

    private var isBalanced: Bool {
        if case .balanced = split.balance { return true }
        return false
    }

    // MARK: - Constants

    private enum Constants {
        static let titleSpacing: CGFloat = 2
    }
}

extension View {
    /// A full-width row on the raised card surface, for the split `List`. The first and last rows
    /// round the card's corners (the list draws none with zero horizontal margins).
    func splitListRow(
        isFirst: Bool,
        isLast: Bool
    ) -> some View {
        let radius = CornerRadius.card
        return listRowInsets(EdgeInsets())
            .listRowBackground(
                UnevenRoundedRectangle(
                    topLeadingRadius: isFirst ? radius : 0,
                    bottomLeadingRadius: isLast ? radius : 0,
                    bottomTrailingRadius: isLast ? radius : 0,
                    topTrailingRadius: isFirst ? radius : 0,
                    style: .continuous
                )
                .fill(AppColors.Background.surfaceRaised)
            )
            .listRowSeparatorTint(AppColors.separator)
            .listRowSeparator(isLast ? .hidden : .automatic, edges: .bottom)
            .listRowSeparator(isFirst ? .hidden : .automatic, edges: .top)
    }

    /// A row that draws its own background (amount card, tags, note), for the split `List`.
    func splitListPlainRow() -> some View {
        listRowInsets(EdgeInsets(top: Spacing.xxs, leading: 0, bottom: Spacing.xxs, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}
