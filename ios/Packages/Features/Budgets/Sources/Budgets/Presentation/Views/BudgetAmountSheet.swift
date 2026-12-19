import Assets
import CoreUI
import SwiftUI

/// The short keypad sheet over the plan editor (like Split's amount sheet): the line's name, the
/// amount as on Add Transaction, the keypad, and Done.
struct BudgetAmountSheet: View {
    // MARK: - Constructors

    init(
        input: BudgetPlanEditorViewModel.AmountInput,
        currencyCode: String,
        onKey: @escaping (KeypadKey) -> Void,
        onConfirm: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.input = input
        self.currencyCode = currencyCode
        self.onKey = onKey
        self.onConfirm = onConfirm
        self.onClose = onClose
    }

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: Spacing.sm) {
            header
            AmountValueView(value: input.text, currency: currencyCode)
                .padding(.vertical, Spacing.md)
                .frame(maxWidth: .infinity)
                .cardBackground(.raised)
            KeypadView(decimalSeparator: AmountInputBuffer.decimalSeparator, deleteLabel: Strings.Common.delete, onKey: onKey)
            PrimaryActionButton(Strings.Common.done, action: onConfirm)
                .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.amountSheetDone)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.md)
        .padding(.bottom, Spacing.sm)
        .background(AppColors.Background.sheet)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        .presentationDetents([.height(max(contentHeight, Constants.minimumHeight))])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(CornerRadius.sheet)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.amountSheet)
    }

    private var header: some View {
        ZStack {
            Text(input.title)
                .font(AppFonts.headline)
                .foregroundStyle(AppColors.Text.primary)
                .lineLimit(1)
                .padding(.horizontal, Size.touchTarget + Spacing.xs)
                .accessibilityAddTraits(.isHeader)
            HStack {
                GlassIconButton(systemName: Icons.AppUI.close, accessibilityLabel: Strings.Common.close, action: onClose)
                    .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.amountSheetClose)
                Spacer()
            }
        }
    }

    // MARK: - Private Variables

    @State private var contentHeight: CGFloat = Constants.minimumHeight

    private let input: BudgetPlanEditorViewModel.AmountInput
    private let currencyCode: String
    private let onKey: (KeypadKey) -> Void
    private let onConfirm: () -> Void
    private let onClose: () -> Void

    // MARK: - Constants

    private enum Constants {
        static let minimumHeight: CGFloat = 320
    }
}
