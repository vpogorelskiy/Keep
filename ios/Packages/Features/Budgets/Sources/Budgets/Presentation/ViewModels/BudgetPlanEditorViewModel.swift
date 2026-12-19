import Analytics
import Assets
import BudgetsApi
import CategoriesApi
import Combine
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import Foundation

/// What the plan editor reads and writes.
@MainActor
public protocol BudgetPlanEditorViewModelDeps {
    var getBudgetPlanUseCase: GetBudgetPlanUseCase { get }
    var saveBudgetPlanUseCase: SaveBudgetPlanUseCase { get }
    var deleteBudgetPlanUseCase: DeleteBudgetPlanUseCase { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var analytics: any AnalyticsService { get }
    var defaultCurrencyCode: String { get }
}

/// The plan editor (Penpot "Edit Budget / …"): expected income, category lines, Everything else.
///
/// Amounts are edited in the default currency; lines saved in another currency are shown converted
/// and keep their currency unless the user changes them.
@MainActor
final class BudgetPlanEditorViewModel: ObservableObject, BudgetPlanEditorContext {
    typealias Deps = BudgetPlanEditorViewModelDeps

    /// One editable line.
    struct Line: Identifiable, Equatable {
        let id: String
        let kind: BudgetLine.Kind
        let categoryId: String?
        let title: String
        let iconId: String?
        /// In `currencyCode`.
        var amount: Amount
        /// The stored line when it hasn't been edited (it's written back unchanged).
        var original: BudgetLine?
    }

    /// Shares of the summary bar (0...1 each): categories, everything else, and savings or the part
    /// over the income.
    struct BarShares: Equatable {
        let categories: Double
        let other: Double
        let rest: Double
    }

    /// The amount being typed on the keypad sheet.
    struct AmountInput: Identifiable, Equatable {
        let lineId: String
        let title: String
        var text: String

        var id: String { lineId }
    }

    // MARK: - Public Variables

    @Published private(set) var isLoaded = false
    @Published private(set) var income: Line
    @Published private(set) var categoryLines: [Line] = []
    @Published private(set) var other: Line
    @Published var amountInput: AmountInput?
    @Published private(set) var isSaving = false
    @Published var errorMessage: String?
    @Published var isDeleteConfirmationPresented = false
    /// Set when the editor should close (saved or deleted).
    @Published private(set) var isFinished = false

    let currencyCode: String
    private(set) var hasExistingPlan = false

    var plannedSpending: Amount { categoryLines.map(\.amount).sum() + other.amount }
    var savings: Amount { income.amount - plannedSpending }
    var isOverPlanned: Bool { savings < .zero }
    /// Not before the plan has loaded: saving an editor that failed to load would write over the stored plan.
    var canSave: Bool { isLoaded && income.amount > .zero && !isSaving }
    var categoryIdsInPlan: Set<String> { Set(categoryLines.compactMap(\.categoryId)) }

    /// Shares of the summary bar.
    ///
    /// Whose scale is the larger of the income and the planned spending, so the segments always add up to the
    /// whole bar. Over the income, the income is filled by the categories first, then Everything else, and
    /// `rest` is the part over the income.
    var barShares: BarShares {
        let total = max(income.amount, plannedSpending).doubleValue
        guard total > 0 else { return BarShares(categories: 0, other: 0, rest: 0) }
        let categories = categoryLines.map(\.amount).sum()
        guard isOverPlanned else {
            return BarShares(categories: categories.doubleValue / total, other: other.amount.doubleValue / total, rest: savings.doubleValue / total)
        }
        let shownCategories = min(categories, income.amount)
        let shownOther = min(other.amount, income.amount - shownCategories)
        let over = plannedSpending - income.amount
        return BarShares(categories: shownCategories.doubleValue / total, other: shownOther.doubleValue / total, rest: over.doubleValue / total)
    }

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
        self.currencyCode = deps.defaultCurrencyCode
        income = Line(id: BudgetLine.incomeId, kind: .income, categoryId: nil, title: Strings.BudgetEditor.expectedIncome, iconId: nil, amount: .zero)
        other = Line(id: BudgetLine.otherId, kind: .other, categoryId: nil, title: Strings.Budgets.everythingElse, iconId: nil, amount: .zero)
    }

    // MARK: - Public Methods

    /// Loads the current plan once (later remote changes don't overwrite the user's edits).
    func load() async {
        guard !isLoaded else { return }
        do {
            let lines = try await deps.getBudgetPlanUseCase.execute()
            let categories = try await deps.getCategoriesUseCase.execute()
            let rates = try await deps.getCurrenciesUseCase.execute()
            apply(lines: lines, categories: categories, rates: Dictionary(rates.map { ($0.id, $0.exchangeRate) }) { first, _ in first })
            isLoaded = true
        } catch is CancellationError {
            Logger.shared.info("Budget editor: load cancelled")
        } catch {
            // No load-error UI is decided (task notes): the editor stays read-only (`canSave` is false).
            Logger.shared.error("Budget editor: failed to load the plan: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .budgetLine, operation: .read)
        }
    }

    func addCategories(_ categoryIds: [String]) {
        Task { await appendCategories(categoryIds) }
    }

    func beginEditing(lineId: String) {
        guard isLoaded, let line = line(id: lineId) else { return }
        amountInput = AmountInput(
            lineId: lineId,
            title: line.title,
            text: line.amount.isZero ? "" : line.amount.plainString()
        )
    }

    func pressKey(_ key: KeypadKey) {
        guard var input = amountInput else { return }
        input.text = AmountInputBuffer.applying(key, to: input.text)
        amountInput = input
    }

    func confirmAmount() {
        guard let input = amountInput else { return }
        let parsed = input.text.isEmpty ? .zero : Amount(string: input.text, fractionDigits: Amount.fractionDigits(currencyCode: currencyCode))
        if parsed == nil {
            Logger.shared.error("Budget editor: keypad text \"\(input.text)\" isn't an amount; using 0")
        }
        let amount = min((parsed ?? .zero).magnitude, Amount.maxInputMagnitude)
        update(lineId: input.lineId) { line in
            // An unchanged amount keeps the stored line (and its currency) as it is.
            guard amount != line.amount else { return }
            line.amount = amount
            line.original = nil
        }
        amountInput = nil
    }

    func removeLine(id: String) {
        categoryLines.removeAll { $0.id == id }
        if amountInput?.lineId == id { amountInput = nil }
    }

    func save() async {
        guard canSave else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await deps.saveBudgetPlanUseCase.execute(lines: planLines(), previous: loadedLines)
            isFinished = true
        } catch {
            Logger.shared.error("Budget editor: save failed: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .budgetLine, operation: .save)
            errorMessage = Strings.BudgetEditor.saveFailed
        }
    }

    func deletePlan() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await deps.deleteBudgetPlanUseCase.execute()
            isFinished = true
        } catch {
            Logger.shared.error("Budget editor: delete failed: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .budgetLine, operation: .delete)
            errorMessage = Strings.BudgetEditor.deleteFailed
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var loadedLines: [BudgetLine] = []
    private var categoriesById: [String: SpendingCategory] = [:]
}

// MARK: - Private Methods

private extension BudgetPlanEditorViewModel {
    func apply(
        lines: [BudgetLine],
        categories: [SpendingCategory],
        rates: [String: Double]
    ) {
        loadedLines = lines
        hasExistingPlan = !lines.isEmpty
        categoriesById = Dictionary(categories.map { ($0.id, $0) }) { first, _ in first }
        let missingRates = Set(lines.map(\.currencyCode).filter { code in
            code != currencyCode && ((rates[code] ?? 0) <= 0 || (rates[currencyCode] ?? 0) <= 0)
        })
        if !missingRates.isEmpty {
            // Shown 1:1, as Overview and the Budget tab do, but never unnoticed.
            Logger.shared.error("Budget editor: no exchange rate for \(missingRates.sorted()), shown 1:1")
        }
        let display: (BudgetLine) -> Amount = { [currencyCode] line in
            CurrencyConversion.convert(line.amount, from: line.currencyCode, to: currencyCode, ratesByCode: rates)
        }
        if let line = lines.first(where: { $0.kind == .income }) {
            income.amount = display(line)
            income.original = line
        }
        if let line = lines.first(where: { $0.kind == .other }) {
            other.amount = display(line)
            other.original = line
        }
        // Lines whose category no longer exists stay hidden; saving keeps them (they're not "removed").
        categoryLines = lines.filter { $0.kind == .category }.compactMap { line in
            guard let categoryId = line.categoryId, let category = categoriesById[categoryId] else { return nil }
            return Line(id: line.id, kind: .category, categoryId: categoryId, title: category.name, iconId: category.icon ?? Icons.Categories.default, amount: display(line), original: line)
        }
    }

    func appendCategories(_ categoryIds: [String]) async {
        if categoriesById.isEmpty {
            do {
                let categories = try await deps.getCategoriesUseCase.execute()
                categoriesById = Dictionary(categories.map { ($0.id, $0) }) { first, _ in first }
            } catch {
                Logger.shared.error("Budget editor: failed to load categories: \(error)")
                deps.analytics.trackError(layer: .presentation, error: error, entityType: .category, operation: .read)
                return
            }
        }
        let existing = categoryIdsInPlan
        for id in categoryIds where !existing.contains(id) {
            guard let category = categoriesById[id] else { continue }
            categoryLines.append(Line(id: id, kind: .category, categoryId: id, title: category.name, iconId: category.icon ?? Icons.Categories.default, amount: .zero))
        }
    }

    func line(id: String) -> Line? {
        if id == income.id { return income }
        if id == other.id { return other }
        return categoryLines.first { $0.id == id }
    }

    func update(
        lineId: String,
        _ change: (inout Line) -> Void
    ) {
        if lineId == income.id {
            change(&income)
        } else if lineId == other.id {
            change(&other)
        } else if let index = categoryLines.firstIndex(where: { $0.id == lineId }) {
            change(&categoryLines[index])
        }
    }

    /// The plan to save: unchanged lines as stored, edited ones in the default currency. Lines of
    /// deleted categories (hidden here) are kept so saving doesn't remove them.
    func planLines() -> [BudgetLine] {
        let visibleIds = Set(categoryLines.map(\.id))
        let hidden = loadedLines.filter { $0.kind == .category && !visibleIds.contains($0.id) && categoriesById[$0.categoryId ?? ""] == nil }
        return [income, other].map(budgetLine) + categoryLines.map(budgetLine) + hidden
    }

    func budgetLine(_ line: Line) -> BudgetLine {
        if let original = line.original { return original }
        return BudgetLine(id: line.id, kind: line.kind, categoryId: line.categoryId, amount: line.amount, currencyCode: currencyCode)
    }
}
