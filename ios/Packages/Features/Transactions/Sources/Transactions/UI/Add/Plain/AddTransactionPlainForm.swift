import Assets
import CoreDomain
import CoreUI
import HelpApi
import Icons
import SwiftUI
import TransactionsApi

/// The plain Add Transaction form: Expense, Income and Transfer share the type picker, tags, note and
/// keypad. It has no container of its own: its rows go straight into the sheet's stack, so each keeps
/// its own transition when split mode replaces the form.
struct AddTransactionPlainForm: View {
    // MARK: - Constructors

    init(
        viewModel: PlainFormViewModel,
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
        // Tapping split locks the type: a split keeps Expense or Income as it was.
        typePicker
            .voiceFilledOutline(isOutlined(.type), shape: Capsule())
            .transition(.opacity)
        amountSection
        categoryRow
        tagsRow
        noteRow
        KeypadView(
            decimalSeparator: AmountInputBuffer.decimalSeparator,
            deleteLabel: Strings.Common.delete
        ) { key in
            viewModel.pressKey(key)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var typePicker: some View {
        CapsuleSegmentedControl(
            selection: Binding(get: { viewModel.type }, set: { viewModel.setType($0) }),
            segments: TransactionType.allCases.map { .init($0, title: Strings.Common.typeName($0.rawValue)) }
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Transactions.typeSegment)
    }

    @ViewBuilder private var amountSection: some View {
        switch viewModel.state.amountType {
        case .expense(let amount, _), .income(let amount, _):
            TransactionAmountCard(amount: amount, onAccountTap: pickFromAccount)
                .voiceFilledOutline(isOutlined(.amount) || isOutlined(.account), shape: cardOutlineShape)
        case let .transfer(from, to, selected):
            VStack(spacing: Spacing.xs) {
                TransferAmountCard(
                    amount: from,
                    section: .from,
                    isFocused: selected == .from,
                    footnote: nil,
                    onFocus: { viewModel.selectAmountSection(.from) },
                    onAccountTap: pickFromAccount
                )
                .voiceFilledOutline(isOutlined(.amount) || isOutlined(.account), shape: cardOutlineShape)
                TransferAmountCard(
                    amount: to,
                    section: .to,
                    isFocused: selected == .to,
                    footnote: viewModel.state.exchangeRateText,
                    onFocus: { viewModel.selectAmountSection(.to) },
                    onAccountTap: { actionHandler.handle(AddTransactionActions.selectToAccount) }
                )
                .voiceFilledOutline(isOutlined(.toAccount), shape: cardOutlineShape)
            }
        }
    }

    @ViewBuilder private var categoryRow: some View {
        switch viewModel.state.amountType {
        case .expense(_, let category), .income(_, let category):
            HStack(spacing: Spacing.xs) {
                if viewModel.state.isSplitAvailable {
                    splitButton
                }
                CategoryButton(
                    row: category,
                    onTap: {
                        if let categoryType = viewModel.type.categoryType {
                            actionHandler.handle(AddTransactionActions.selectCategory(categoryType: categoryType))
                        }
                    },
                    onClear: { viewModel.setCategory(categoryId: nil) }
                )
                .voiceFilledOutline(isOutlined(.category), shape: controlOutlineShape)
            }
        case .transfer:
            EmptyView()
        }
    }

    /// Round split button left of the category button, in the same column as the tag chip. Its
    /// "Split a receipt" tip shows once a few transactions were saved (ADR 0062).
    private var splitButton: some View {
        CircleIconButton(
            image: Image(customSymbol: Icons.Transactions.split),
            accessibilityLabel: Strings.Transactions.splitButton,
            on: .raised
        ) {
            actionHandler.handle(SplitTransactionActions.requestSplit)
        }
        .accessibilityIdentifier(UITestIdentifiers.Transactions.splitButton)
        .featureTip(.splitReceipt, arrowEdge: .top)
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

    /// Owned by the sheet's view model.
    @ObservedObject private var viewModel: PlainFormViewModel
    @Environment(\.actionHandler)
    private var actionHandler
    private let outlinedFields: Set<AddTransactionPrefill.Field>
    private let onOpenTags: () -> Void
    private let onOpenNote: () -> Void
}

// MARK: - Private Methods

private extension AddTransactionPlainForm {
    func pickFromAccount() {
        actionHandler.handle(AddTransactionActions.selectFromAccount)
    }

    func isOutlined(_ field: AddTransactionPrefill.Field) -> Bool {
        outlinedFields.contains(field)
    }

    var cardOutlineShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous)
    }

    var controlOutlineShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
    }
}
