import Assets
import CoreUI
import SwiftUI
import TransactionsApi

/// The short sheets over Split Transaction: Receipt Total (amount, keypad, Done) and Add Category
/// (amount, category, keypad, Add), both on `AmountKeypadSheet`. Assign remaining shows only the
/// category picker.
struct SplitAmountSheet: View {
    // MARK: - Constructors

    init(
        state: SplitInputViewState,
        categoryPicker: any SplitCategoryPickerProviding,
        onKey: @escaping (KeypadKey) -> Void,
        onSelectCategory: @escaping (String) -> Void,
        onConfirm: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.state = state
        self.categoryPicker = categoryPicker
        self.onKey = onKey
        self.onSelectCategory = onSelectCategory
        self.onConfirm = onConfirm
        self.onClose = onClose
    }

    // MARK: - UI Structure

    var body: some View {
        Group {
            if state.kind == .remainderCategory {
                categoryPicker.categoryPicker(type: state.categoryType) { id in
                    onSelectCategory(id)
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(CornerRadius.sheet)
            } else {
                amountContent
            }
        }
    }

    private var amountContent: some View {
        AmountKeypadSheet(
            title: state.title,
            amountValue: state.amountValue,
            currency: state.currency,
            hint: state.hint,
            isHintNegative: state.isHintNegative,
            confirmTitle: state.confirmTitle,
            isConfirmEnabled: state.isConfirmEnabled,
            onKey: onKey,
            onConfirm: onConfirm,
            onClose: onClose
        ) {
            if case .part = state.kind {
                CategoryButton(row: state.category) {
                    isCategoryPickerPresented = true
                }
            }
        }
        .sheet(isPresented: $isCategoryPickerPresented) {
            categoryPicker.categoryPicker(type: state.categoryType) { id in
                onSelectCategory(id)
                isCategoryPickerPresented = false
            }
        }
    }

    // MARK: - Private Variables

    @State private var isCategoryPickerPresented = false

    private let state: SplitInputViewState
    private let categoryPicker: any SplitCategoryPickerProviding
    private let onKey: (KeypadKey) -> Void
    private let onSelectCategory: (String) -> Void
    private let onConfirm: () -> Void
    private let onClose: () -> Void
}
