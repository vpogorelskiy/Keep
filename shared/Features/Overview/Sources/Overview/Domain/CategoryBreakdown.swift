import CoreDomain
import CoreUtilities
import Foundation

/// A category with its spending amount for the selected period.
///
/// Expense amounts are negative and income amounts positive, as stored.
public struct CategorySpending: Identifiable, Equatable {
    // MARK: - Public Variables

    public let category: SpendingCategory
    public let amount: Amount
    /// `true` for the "No subcategory" row of a drill-down: transactions assigned to the parent
    /// itself (`category` is the parent).
    public let isParentOwn: Bool

    public var id: String { category.id }

    // MARK: - Constructors

    public init(
        category: SpendingCategory,
        amount: Amount,
        isParentOwn: Bool = false
    ) {
        self.category = category
        self.amount = amount
        self.isParentOwn = isParentOwn
    }
}

/// The donut and its "By category" rows for one period.
///
/// Colors are assigned in order of share. At most `maxSlices` slices are drawn: when there are more
/// categories, the largest `maxSlices - 1` keep their own slice and the rest share one "Other"
/// slice. Every category still gets its own row (so it can be drilled into); rows grouped into
/// Other use the Other color.
public struct CategoryBreakdown: Equatable {
    public struct Row: Identifiable, Equatable {
        // MARK: - Public Variables

        public let spending: CategorySpending
        /// 0...1 of the period total.
        public let share: Double
        /// Whole percentage; the rows' percentages add up to 100.
        public let percent: Int
        /// Palette index, or `nil` when the category is grouped into Other.
        public let colorIndex: Int?

        public var id: String { spending.id }
    }

    public struct Slice: Identifiable, Equatable {
        public enum Kind: Equatable {
            case category(id: String)
            case other
        }

        // MARK: - Public Variables

        public let kind: Kind
        /// Unsigned slice size in the default currency.
        public let magnitude: Decimal
        /// 0...1 of the period total; 0 when the total is 0.
        public let share: Double
        /// Whole percentage: the row's, or the sum of the grouped rows' for Other, so it matches the list.
        public let percent: Int
        /// Palette index, or `nil` for Other.
        public let colorIndex: Int?

        public var id: String {
            switch kind {
            case .category(let id): id
            case .other: Constants.otherSliceId
            }
        }
    }

    // MARK: - Public Variables

    public static let empty = CategoryBreakdown(rows: [], slices: [], total: .zero)

    public let rows: [Row]
    public let slices: [Slice]
    /// Sum of all rows, signed as stored (negative for expenses).
    public let total: Amount

    // MARK: - Constructors

    /// - Parameter spendings: rows sorted by decreasing magnitude.
    public init(
        spendings: [CategorySpending],
        maxSlices: Int = Constants.maxSlices
    ) {
        let magnitudes = spendings.map { $0.amount.magnitude.decimal }
        let totalMagnitude = magnitudes.reduce(0, +)
        let percents = Self.wholePercents(for: magnitudes)
        let groupsOther = spendings.count > maxSlices
        let ownSliceCount = groupsOther ? maxSlices - 1 : spendings.count

        let rows = spendings.enumerated().map { index, spending in
            Row(
                spending: spending,
                share: totalMagnitude > 0 ? (magnitudes[index] / totalMagnitude).doubleValue : 0,
                percent: percents[index],
                colorIndex: index < ownSliceCount ? index : nil
            )
        }

        var slices = rows.prefix(ownSliceCount).enumerated().map { index, row in
            Slice(
                kind: .category(id: row.id),
                magnitude: magnitudes[index],
                share: row.share,
                percent: row.percent,
                colorIndex: index
            )
        }
        if groupsOther {
            let otherMagnitude = magnitudes.dropFirst(ownSliceCount).reduce(0, +)
            let otherRows = rows.dropFirst(ownSliceCount)
            slices.append(Slice(
                kind: .other,
                magnitude: otherMagnitude,
                share: totalMagnitude > 0 ? (otherMagnitude / totalMagnitude).doubleValue : 0,
                percent: otherRows.map(\.percent).reduce(0, +),
                colorIndex: nil
            ))
        }

        self.init(rows: rows, slices: slices, total: spendings.map(\.amount).sum())
    }

    private init(
        rows: [Row],
        slices: [Slice],
        total: Amount
    ) {
        self.rows = rows
        self.slices = slices
        self.total = total
    }

    // MARK: - Public Methods

    func slice(id: String) -> Slice? {
        slices.first { $0.id == id }
    }

    /// The rows a slice stands for: its category's row, or every row grouped into Other (in list order).
    func sliceRows(_ slice: Slice) -> [Row] {
        switch slice.kind {
        case .category(let id): rows.filter { $0.id == id }
        case .other: rows.filter { $0.colorIndex == nil }
        }
    }

    /// The list order while `slice` is selected: its rows first, then the rest, each in their original order.
    ///
    /// Without a selection the original order.
    func orderedRows(selecting slice: Slice?) -> [Row] {
        guard let slice else { return rows }
        let selectedIds = Set(sliceRows(slice).map(\.id))
        return rows.filter { selectedIds.contains($0.id) } + rows.filter { !selectedIds.contains($0.id) }
    }

    /// Whole percentages that add up to exactly 100 (largest remainder method). Ties go to the
    /// earlier (larger) entry. All zeros when the total is zero.
    static func wholePercents(for magnitudes: [Decimal]) -> [Int] {
        let total = magnitudes.reduce(0, +)
        guard total > 0 else { return magnitudes.map { _ in 0 } }

        let exact = magnitudes.map { $0 / total * Constants.hundred }
        var percents = exact.map { NSDecimalNumber(decimal: $0.rounded(0, .down)).intValue }
        let missing = Int(truncating: Constants.hundred as NSDecimalNumber) - percents.reduce(0, +)
        let byRemainder = exact.indices.sorted { lhs, rhs in
            let lhsRemainder = exact[lhs] - Decimal(percents[lhs])
            let rhsRemainder = exact[rhs] - Decimal(percents[rhs])
            return lhsRemainder == rhsRemainder ? lhs < rhs : lhsRemainder > rhsRemainder
        }
        for index in byRemainder.prefix(missing) {
            percents[index] += 1
        }
        return percents
    }

    // MARK: - Constants

    public enum Constants {
        public static let maxSlices = 8
        static let otherSliceId = "overview.slice.other"
        static let hundred: Decimal = 100
    }
}
