import CoreDomain
import CoreUI
import Foundation

/// One part of a split: a category and the share of the receipt total assigned to it.
struct SplitPart: Equatable, Identifiable {
    // MARK: - Public Variables

    /// The part's transaction id (kept when editing a saved split, new otherwise).
    let id: String
    /// Nil only for a saved part without a category (legacy or imported); new parts always have one.
    var categoryId: String?
    var amount: Amount
    /// Creation date of a saved part; nil for parts added in this session.
    var createdAt: Date?

    // MARK: - Constructors

    init(
        id: String = UUID().uuidString,
        categoryId: String?,
        amount: Amount,
        createdAt: Date? = nil
    ) {
        self.id = id
        self.categoryId = categoryId
        self.amount = amount
        self.createdAt = createdAt
    }
}

/// A receipt total broken down into parts. Nothing here changes the total or a part's amount on
/// its own: mismatches are reported (`remainder`, `overage`), never corrected.
struct SplitBreakdown: Equatable {
    // MARK: - Public Variables

    var total: Amount
    var parts: [SplitPart]

    var assigned: Amount {
        parts.reduce(Amount.zero) { $0 + $1.amount }
    }

    /// What is still unassigned; negative when the parts add up to more than the total.
    var remainder: Amount {
        total - assigned
    }

    var isOver: Bool {
        assigned > total
    }

    /// How much the parts exceed the total; zero when they don't.
    var overage: Amount {
        isOver ? assigned - total : .zero
    }

    /// A split can only be saved when every part of the total is assigned exactly.
    var canSave: Bool {
        !parts.isEmpty && total > .zero && remainder.isZero
    }

    // MARK: - Constructors

    init(
        total: Amount,
        parts: [SplitPart] = []
    ) {
        self.total = total
        self.parts = parts
    }

    // MARK: - Public Methods

    /// The remainder if `partId`'s amount were left out, for the hint while that part is edited.
    func remainder(excluding partId: String?) -> Amount {
        guard let partId, let part = parts.first(where: { $0.id == partId }) else { return remainder }
        return remainder + part.amount
    }

    /// "Set total": the explicit user action that makes the total match the parts.
    mutating func setTotalToAssigned() {
        total = assigned
    }

    /// Adds a part, or replaces the part with the same id.
    mutating func upsert(_ part: SplitPart) {
        if let index = parts.firstIndex(where: { $0.id == part.id }) {
            parts[index] = part
        } else {
            parts.append(part)
        }
    }

    mutating func deletePart(id: String) {
        parts.removeAll { $0.id == id }
    }
}

/// What the plain form held when a split started. The form itself keeps it, so cancelling the split's
/// first input returns to it as it was.
struct SplitOrigin: Equatable {
    let fromAmount: String
    let categoryId: String?
}

/// The value being typed in split mode, if any. Each case has its own short sheet in the UI.
enum SplitInput: Equatable {
    /// The receipt total. `nextCategoryId` starts a part for it once the total is done (a split
    /// started with amount 0 and a picked category).
    case total(text: String, nextCategoryId: String?)
    /// A part: a new one, or an existing one when `partId` is set.
    case part(partId: String?, text: String, categoryId: String?)
    /// The category for the unassigned remainder; the part gets the remainder as its amount.
    case remainderCategory
}

/// Split mode of the Add Transaction sheet, from the split tap to save or cancel.
///
/// It holds the breakdown, the input in progress and the entry rules from the Add → Split table (B5):
///
/// | amount | category | first input                    |
/// |--------|----------|--------------------------------|
/// | 0      | none     | total                          |
/// | 0      | picked   | total, then a part for it      |
/// | > 0    | none     | none (Assign remaining row)    |
/// | > 0    | picked   | a part for that category       |
///
/// While `origin` is set (the first input is open), cancelling it abandons the split; the split becomes real once that first input is completed.
struct SplitSession: Equatable {
    // MARK: - Public Variables

    private(set) var breakdown: SplitBreakdown
    private(set) var input: SplitInput?
    /// What Add Transaction held before the split; set only while the split's first input is open.
    private(set) var origin: SplitOrigin?

    /// Cancel on the open input abandons the split.
    var isProvisional: Bool {
        origin != nil
    }

    // MARK: - Constructors

    /// Starts a split from what the plain form holds (`origin`); `amount` is its parsed amount.
    static func begin(from origin: SplitOrigin, amount: Amount) -> SplitSession {
        switch (amount > .zero, origin.categoryId) {
        case (false, let categoryId):
            return SplitSession(
                breakdown: SplitBreakdown(total: .zero),
                input: .total(text: "", nextCategoryId: categoryId),
                origin: origin
            )
        case (true, nil):
            return SplitSession(breakdown: SplitBreakdown(total: amount), input: nil, origin: nil)
        case (true, let categoryId?):
            return SplitSession(
                breakdown: SplitBreakdown(total: amount),
                input: .part(partId: nil, text: "", categoryId: categoryId),
                origin: origin
            )
        }
    }

    /// Opens a saved split for editing; there is nothing to revert to.
    static func editing(_ breakdown: SplitBreakdown) -> SplitSession {
        SplitSession(breakdown: breakdown, input: nil, origin: nil)
    }

    private init(
        breakdown: SplitBreakdown,
        input: SplitInput?,
        origin: SplitOrigin?
    ) {
        self.breakdown = breakdown
        self.input = input
        self.origin = origin
    }

    // MARK: - Public Methods

    mutating func editTotal(currencyCode: String) {
        input = .total(text: Self.text(for: breakdown.total, currencyCode: currencyCode), nextCategoryId: nil)
    }

    mutating func addPart() {
        input = .part(partId: nil, text: "", categoryId: nil)
    }

    mutating func editPart(id: String, currencyCode: String) {
        guard let part = breakdown.parts.first(where: { $0.id == id }) else { return }
        input = .part(partId: id, text: Self.text(for: part.amount, currencyCode: currencyCode), categoryId: part.categoryId)
    }

    mutating func assignRemaining() {
        guard breakdown.remainder > .zero else { return }
        input = .remainderCategory
    }

    mutating func pressKey(_ key: KeypadKey) {
        switch input {
        case let .total(text, nextCategoryId):
            input = .total(text: AmountInputBuffer.applying(key, to: text), nextCategoryId: nextCategoryId)
        case let .part(partId, text, categoryId):
            input = .part(partId: partId, text: AmountInputBuffer.applying(key, to: text), categoryId: categoryId)
        case .remainderCategory, nil:
            break
        }
    }

    mutating func setInputCategory(_ categoryId: String) {
        guard case let .part(partId, text, _) = input else { return }
        input = .part(partId: partId, text: text, categoryId: categoryId)
    }

    /// The amount typed in the open input, rounded to `currencyCode`.
    func inputAmount(currencyCode: String) -> Amount? {
        switch input {
        case .total(let text, _), .part(_, let text, _):
            TransactionValidation.parsedAmount(text, currencyCode: currencyCode)
        case .remainderCategory, nil:
            nil
        }
    }

    /// Whether Done / Add can be tapped. Add stays enabled when the part would go over the total.
    func canConfirmInput(currencyCode: String) -> Bool {
        guard let amount = inputAmount(currencyCode: currencyCode), amount > .zero else { return false }
        if case .part(_, _, let categoryId) = input { return categoryId != nil }
        return true
    }

    /// Applies the open input (Done / Add). Returns false when it can't be confirmed yet.
    @discardableResult
    mutating func confirmInput(currencyCode: String) -> Bool {
        guard canConfirmInput(currencyCode: currencyCode),
              let amount = inputAmount(currencyCode: currencyCode) else { return false }
        switch input {
        case .total(_, let nextCategoryId):
            breakdown.total = amount
            input = nextCategoryId.map { .part(partId: nil, text: "", categoryId: $0) }
        case let .part(partId, _, categoryId?):
            let createdAt = partId.flatMap { id in breakdown.parts.first { $0.id == id }?.createdAt }
            breakdown.upsert(SplitPart(id: partId ?? UUID().uuidString, categoryId: categoryId, amount: amount, createdAt: createdAt))
            input = nil
        case .part, .remainderCategory, nil:
            return false
        }
        origin = nil
        return true
    }

    /// Picks the category for the remainder: a new part with the remainder as its amount.
    mutating func assignRemaining(categoryId: String) {
        guard case .remainderCategory = input else { return }
        let remainder = breakdown.remainder
        if remainder > .zero {
            breakdown.upsert(SplitPart(categoryId: categoryId, amount: remainder))
        }
        input = nil
    }

    /// Closes the open input. Returns the origin when this was the split's first input: the split is
    /// abandoned and the caller shows the plain form again. Nil: only the input closes.
    mutating func cancelInput() -> SplitOrigin? {
        input = nil
        defer { origin = nil }
        return origin
    }

    mutating func deletePart(id: String) {
        breakdown.deletePart(id: id)
    }

    mutating func setTotalToAssigned() {
        breakdown.setTotalToAssigned()
    }
}

// MARK: - Private Methods

private extension SplitSession {
    static func text(for amount: Amount, currencyCode: String) -> String {
        amount.isZero ? "" : amount.magnitude.rounded(toCurrency: currencyCode).plainString()
    }
}
