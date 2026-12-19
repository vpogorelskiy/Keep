import Assets
import CoreDomain
import CoreUI
import SwiftUI
import TransactionsApi

/// The split form of the Add Transaction sheet (Split Transaction): the receipt total, the category
/// rows, then tags and note. The sheet keeps the split input sheet and the chrome around it.
struct AddTransactionSplitForm: View {
    // MARK: - Constructors

    init(
        viewModel: SplitFormViewModel,
        outlinedFields: Set<AddTransactionPrefill.Field>,
        onOpenTags: @escaping () -> Void,
        onOpenNote: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.outlinedFields = outlinedFields
        self.onOpenTags = onOpenTags
        self.onOpenNote = onOpenNote
    }

    // MARK: - UI Structure

    var body: some View {
        List {
            Section {
                totalCard
            }
            .splitListPlainRow()

            Section {
                SplitCategoryRows(
                    split: viewModel.state,
                    actions: .init(
                        editRow: { viewModel.editRow(id: $0) },
                        deleteRow: { viewModel.deleteRow(id: $0) },
                        assignRemaining: { viewModel.assignRemaining() },
                        setTotal: { viewModel.setTotalToAssigned() },
                        addCategory: viewModel.addCategory
                    )
                )
            } header: {
                SectionHeader(
                    Strings.Transactions.splitHeader,
                    trailing: viewModel.state.progressText,
                    trailingColor: viewModel.state.isOver ? AppColors.Money.negative : AppColors.Text.secondary
                )
                .listRowInsets(EdgeInsets())
                .accessibilityIdentifier(UITestIdentifiers.Split.header)
            }

            Section {
                tagsRow.splitListPlainRow()
                noteRow.splitListPlainRow()
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .contentMargins(.horizontal, 0, for: .scrollContent)
        .contentMargins(.top, 0, for: .scrollContent)
        .listSectionSpacing(Spacing.sm)
        .environment(\.defaultMinListRowHeight, 0)
    }

    private var totalCard: some View {
        TransactionAmountCard(
            amount: .init(value: viewModel.state.totalValue, account: viewModel.state.account, currency: viewModel.state.currency),
            onAccountTap: { actionHandler.handle(AddTransactionActions.selectFromAccount) },
            onAmountTap: viewModel.editTotal
        )
    }

    private var tagsRow: some View {
        TransactionTagsRow(
            tags: viewModel.details.tagChips,
            outlinesSelected: isOutlined(.tags),
            onOpenPicker: onOpenTags
        ) { tag in
            withTransaction(Transaction(animation: nil)) {
                viewModel.details.toggleTag(tag)
            }
        }
    }

    private var noteRow: some View {
        TransactionNoteRow(notes: viewModel.details.fields.notes, onTap: onOpenNote)
            .voiceFilledOutline(isOutlined(.note), shape: controlOutlineShape)
    }

    // MARK: - Private Variables

    /// Owned by the sheet's view model, while it splits.
    @ObservedObject private var viewModel: SplitFormViewModel
    @Environment(\.actionHandler)
    private var actionHandler
    private let outlinedFields: Set<AddTransactionPrefill.Field>
    private let onOpenTags: () -> Void
    private let onOpenNote: () -> Void
}

// MARK: - Private Methods

private extension AddTransactionSplitForm {
    func isOutlined(_ field: AddTransactionPrefill.Field) -> Bool {
        outlinedFields.contains(field)
    }

    var controlOutlineShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
    }
}
