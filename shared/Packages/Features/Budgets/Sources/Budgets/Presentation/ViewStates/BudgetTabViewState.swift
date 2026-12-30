import Foundation

/// What the Budget tab shows for one month, already formatted. Built by `BudgetTabViewStateBuilder`.
struct BudgetTabViewState: Equatable {
    /// The color of a figure or a bar.
    enum Style: Equatable {
        case primary
        case accent
        case income
        case warning
        case negative
    }

    /// A progress bar filled to `fraction` (may exceed 1, drawn full); `pace` is the share of the
    /// month passed.
    struct Bar: Equatable {
        /// What the bar marks besides its fill.
        enum Marker: Equatable {
            case none
            /// A notch where the plan sits, once the value went past it (share of the bar).
            case planNotch(Double)
            /// A negative value.
            ///
            /// The scale is the shortfall plus the plan, and the fill runs from the start to this zero point (share of
            /// the bar).
            case zeroDot(Double)
        }

        let fraction: Double
        let style: Style
        let pace: Double?
        let marker: Marker

        init(
            fraction: Double,
            style: Style,
            pace: Double?,
            marker: Marker = .none
        ) {
            self.fraction = fraction
            self.style = style
            self.pace = pace
            self.marker = marker
        }
    }

    /// The size of a card's main figure: Spending is large, Savings medium, Income compact.
    enum CardSize: Equatable {
        case large
        case medium
        case compact
    }

    /// The figure a card's value is measured against (plan, expected income, the previous month).
    struct Reference: Equatable {
        let value: String
        let caption: String
        /// The value's color; Home shows the received income in the income color.
        var style: Style = .primary
    }

    /// The line under a card's bar: the difference on the left, an optional detail on the right.
    struct Footer: Equatable {
        let text: String
        let style: Style
        let detail: String?
    }

    /// Spending, Income and Savings share one layout (Penpot "Budget / …").
    ///
    /// The value with its caption on the left, the reference with its caption on the right, an optional bar
    /// and footer.
    struct SummaryCard: Equatable {
        let size: CardSize
        let value: String
        let valueStyle: Style
        let caption: String
        let reference: Reference?
        let bar: Bar?
        let footer: Footer?
        /// VoiceOver reads the card as one element: each figure with its caption, then the footer.
        let accessibilityLabel: String
    }

    /// A planned category or Everything else: the difference on top ("$60"), "over"/"left" under it.
    ///
    /// `statusStyle` stays `.primary` for a line on track; only its bar takes the accent.
    struct LineRow: Identifiable, Equatable {
        let id: String
        let title: String
        /// The category's catalogue icon; nil for Everything else.
        let iconId: String?
        let value: String
        let statusWord: String
        let statusStyle: Style
        let bar: Bar
        let caption: String
        let accessibilityValue: String
    }

    // MARK: - Public Variables

    let hasPlan: Bool
    let spending: SummaryCard
    let income: SummaryCard
    let savings: SummaryCard
    let categoriesHeaderTrailing: String?
    /// Empty without a plan.
    let lines: [LineRow]
}
