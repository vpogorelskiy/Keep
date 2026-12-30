import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import Foundation

/// Builds the display state of split mode from a `SplitSession`: the rows, the balance and the short
/// sheet in progress. Pure, so it is tested without the view model.
struct SplitViewStateBuilder {
    // MARK: - Public Variables

    let categories: [SpendingCategory]
    let account: SelectionRowViewModel.State
    let currency: String
    let type: TransactionType
    var locale: Locale = .current

    // MARK: - Public Methods

    func build(from split: SplitSession) -> SplitViewState {
        let breakdown = split.breakdown
        let rows = breakdown.parts.map { part in
            let category = categories.first { $0.id == part.categoryId }
            return SplitViewState.Row(
                id: part.id,
                iconId: category?.icon,
                title: category?.name ?? Strings.Transactions.formNoCategory,
                amountText: formatted(part.amount)
            )
        }
        return SplitViewState(
            totalValue: breakdown.total.magnitude.rounded(toCurrency: currency).plainString(),
            account: account,
            currency: currency,
            progressText: Strings.Transactions.splitProgress(
                assigned: formatted(breakdown.assigned),
                total: formatted(breakdown.total)
            ),
            isOver: breakdown.isOver,
            rows: rows,
            balance: balance(breakdown),
            kind: type == .income ? .income : .expense,
            input: inputState(split)
        )
    }

    /// A category's row: its icon and name, or the "No category" placeholder.
    static func categoryRow(
        categoryId: String?,
        categories: [SpendingCategory]
    ) -> SelectionRowViewModel.State {
        if let categoryId, let category = categories.first(where: { $0.id == categoryId }) {
            return .loaded(icon: category.icon, title: category.name, colorHex: nil)
        }
        return .empty(placeholder: Strings.Transactions.formNoCategory)
    }
}

// MARK: - Private Methods

private extension SplitViewStateBuilder {
    func balance(_ breakdown: SplitBreakdown) -> SplitViewState.Balance {
        if breakdown.isOver {
            return .over(
                overByText: Strings.Transactions.splitOverBy(formatted(breakdown.overage)),
                newTotalText: Strings.Transactions.splitNewTotal(formatted(breakdown.assigned))
            )
        }
        if breakdown.remainder > .zero {
            return .remaining(amountText: formatted(breakdown.remainder))
        }
        return .balanced
    }

    func inputState(_ split: SplitSession) -> SplitInputViewState? {
        switch split.input {
        case .total(let text, _):
            totalInputState(split, text: text)
        case let .part(partId, text, categoryId):
            partInputState(split, partId: partId, text: text, categoryId: categoryId)
        case .remainderCategory:
            remainderCategoryInputState()
        case nil:
            nil
        }
    }

    func totalInputState(_ split: SplitSession, text: String) -> SplitInputViewState {
        let assigned = split.breakdown.assigned
        return SplitInputViewState(
            kind: .total,
            title: Strings.Transactions.splitReceiptTotal,
            amountValue: text,
            currency: currency,
            hint: split.breakdown.parts.isEmpty
                ? nil
                : Strings.Transactions.splitAssignedHint(formatted(assigned)),
            isHintNegative: false,
            category: .empty(placeholder: ""),
            categoryType: type.categoryType ?? .expense,
            confirmTitle: Strings.Common.done,
            isConfirmEnabled: split.canConfirmInput(currencyCode: currency)
        )
    }

    /// Add or Edit Category for a part. The hint is what stays unassigned after this part, or the overage.
    func partInputState(
        _ split: SplitSession,
        partId: String?,
        text: String,
        categoryId: String?
    ) -> SplitInputViewState {
        let entered = split.inputAmount(currencyCode: currency) ?? .zero
        let left = split.breakdown.remainder(excluding: partId) - entered
        let isEditingPart = partId != nil
        return SplitInputViewState(
            kind: .part(isEditing: isEditingPart),
            title: isEditingPart ? Strings.Transactions.splitEditCategoryTitle : Strings.Transactions.splitAddCategoryTitle,
            amountValue: text,
            currency: currency,
            hint: left < .zero
                ? Strings.Transactions.splitOverHint(formatted(left.magnitude))
                : Strings.Transactions.splitLeftHint(formatted(left)),
            isHintNegative: left < .zero,
            category: Self.categoryRow(categoryId: categoryId, categories: categories),
            categoryType: type.categoryType ?? .expense,
            confirmTitle: isEditingPart ? Strings.Common.done : Strings.Common.add,
            isConfirmEnabled: split.canConfirmInput(currencyCode: currency)
        )
    }

    /// Assign remaining shows only the category picker.
    func remainderCategoryInputState() -> SplitInputViewState {
        SplitInputViewState(
            kind: .remainderCategory,
            title: Strings.Transactions.splitAssignRemaining,
            amountValue: "",
            currency: currency,
            hint: nil,
            isHintNegative: false,
            category: .empty(placeholder: ""),
            categoryType: type.categoryType ?? .expense,
            confirmTitle: Strings.Common.done,
            isConfirmEnabled: false
        )
    }

    func formatted(_ amount: Amount) -> String {
        CurrencyFormatter.format(amount: amount.decimal, currencyCode: currency, locale: locale)
    }
}
