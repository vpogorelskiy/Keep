import Assets
import CoreUI
import CoreUtilities
import SwiftUI

/// Pastel donut with the period total in the center. Slices are colored in order of share;
/// the grouped "Other" slice uses the neutral Other color.
///
/// Tapping a slice selects it (tapping it again clears the selection): the other slices shrink so the
/// selected one reads about 20% larger, and the center shows the slice's name, amount and share.
/// Each slice is also a VoiceOver button.
struct CategoryDonutChart: View {
    /// What the hole shows.
    enum Center: Hashable {
        /// "Total" and the period total; `compactAmountText` is the locale's compact notation
        /// ("$55.6K", "55,6 тыс. ₽"), used when the full amount doesn't fit.
        case total(caption: String, amountText: String, compactAmountText: String)
        /// The selected slice: its name, amount and share of the period total ("38%").
        case selected(name: String, amountText: String, compactAmountText: String, percentText: String)
    }

    /// A slice with what VoiceOver and UI tests know it by.
    struct Item: Identifiable {
        // MARK: - Public Variables

        let slice: CategoryBreakdown.Slice
        let name: String
        /// Amount and share, e.g. "$420.00, 38%".
        let accessibilityValue: String
        let accessibilityIdentifier: String

        var id: String { slice.id }
    }

    // MARK: - Public Variables

    let items: [Item]
    let center: Center
    let selectedSliceId: String?
    let onSelectSlice: (String) -> Void

    // MARK: - UI Structure

    var body: some View {
        chart
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { geometry in
                    centerView
                        .frame(maxWidth: geometry.size.width * Constants.innerRadiusRatio * Constants.centerWidthRatio)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                }
            }
            .overlay {
                GeometryReader { geometry in
                    sliceTargets(in: CGRect(origin: .zero, size: geometry.size))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Constants.horizontalPadding)
            .padding(.vertical, Spacing.md)
            .cardBackground()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Overview.donutChart)
    }

    /// The slices only: the center and the slice targets carry the accessibility.
    private var chart: some View {
        ZStack {
            ForEach(items) { item in
                sector(for: item, outerRadiusRatio: isShrunk(item.id) ? Constants.unselectedOuterRadiusRatio : 1)
                    .fill(OverviewChartColors.slice(colorIndex: item.slice.colorIndex))
            }
        }
        .accessibilityHidden(true)
    }

    /// The amount sits in the middle of the hole in both states.
    ///
    /// Selecting a slice swaps the texts in place: they cross-fade under the caller's animation (identity
    /// follows `center`).
    private var centerView: some View {
        ZStack {
            centerContent
                .id(center)
                .transition(.opacity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(centerAccessibilityLabel)
        .accessibilityValue(centerAccessibilityValue)
        .accessibilityIdentifier(UITestIdentifiers.Overview.donutCenter)
    }

    private var centerContent: some View {
        VStack(spacing: Constants.centerSpacing) {
            switch center {
            case let .total(caption, amountText, compactAmountText):
                captionText(caption)
                centerAmount(amountText, compact: compactAmountText)
                // An invisible line of the same height under the amount keeps it centered, like the
                // percent line does in the selected state.
                captionText(caption)
                    .hidden()
            case let .selected(name, amountText, compactAmountText, percentText):
                captionText(name)
                centerAmount(amountText, compact: compactAmountText)
                captionText(percentText)
            }
        }
    }

    // MARK: - Private Variables

    /// Each slice's start and end as fractions of the full turn, in drawing order.
    private var sliceRanges: [String: ClosedRange<Double>] {
        var ranges: [String: ClosedRange<Double>] = [:]
        var start = 0.0
        for item in items {
            let end = min(start + item.slice.share, 1)
            ranges[item.id] = start...max(start, end)
            start = end
        }
        return ranges
    }

    private var centerAccessibilityLabel: String {
        switch center {
        case let .total(caption, _, _): caption
        case let .selected(name, _, _, _): name
        }
    }

    private var centerAccessibilityValue: String {
        switch center {
        case let .total(_, amountText, _):
            amountText
        case let .selected(_, amountText, _, percentText):
            Strings.Overview.sliceAccessibilityValue(amount: amountText, percent: percentText)
        }
    }

    // MARK: - Constants

    private enum Constants {
        /// The donut fills the card's width less this on each side (Penpot "Overview / Light — Bigger donut":
        /// 298 pt in a 370 pt card).
        static let horizontalPadding: CGFloat = 36
        /// Ring thickness is 0.38 × the outer radius.
        static let innerRadiusRatio: CGFloat = 0.62
        /// While a slice is selected the others shrink to this outer radius, so the selected one (1.0) reads
        /// about 20% larger.
        static let unselectedOuterRadiusRatio: CGFloat = 1 / 1.2
        /// Half of the 4pt gap on each side of a slice.
        static let sideInset: CGFloat = 2
        static let cornerRadius: CGFloat = 7
        static let centerSpacing: CGFloat = 2
        static let centerMinimumScale: CGFloat = 0.6
        /// The center text stays within this share of the hole's diameter, so it never touches the ring.
        static let centerWidthRatio: CGFloat = 0.8
    }
}

// MARK: - Private Methods

private extension CategoryDonutChart {
    /// The slice as drawn, clockwise from 12 o'clock in data order; the hole is the same size for every slice.
    func sector(
        for item: Item,
        outerRadiusRatio: CGFloat
    ) -> DonutSectorShape {
        let range = sliceRanges[item.id] ?? 0...0
        return DonutSectorShape(
            startFraction: range.lowerBound,
            endFraction: range.upperBound,
            innerRadiusRatio: Constants.innerRadiusRatio,
            outerRadiusRatio: outerRadiusRatio,
            sideInset: Constants.sideInset,
            cornerRadius: Constants.cornerRadius
        )
    }

    /// `true` for every slice but the selected one while a slice is selected.
    func isShrunk(_ sliceId: String) -> Bool {
        guard let selectedSliceId else { return false }
        return selectedSliceId != sliceId
    }

    #if os(Android)
    /// One tap area over the whole donut that finds the slice under the finger.
    ///
    /// SkipUI hit-tests a button by its frame, not its shape. TalkBack reads the category rows instead.
    func sliceTargets(in rect: CGRect) -> some View {
        Color.clear
            .frame(width: rect.width, height: rect.height)
            .onTapGesture { location in
                guard let item = items.first(where: { ringPart(of: $0).contains(location, in: rect) }) else { return }
                onSelectSlice(item.id)
            }
    }
    #else
    /// One invisible button per slice, shaped like the full-size ring sector, so a tap lands on the slice
    /// under the finger.
    func sliceTargets(in rect: CGRect) -> some View {
        ZStack {
            ForEach(items) { item in
                let sector = ringPart(of: item)
                Button {
                    onSelectSlice(item.id)
                } label: {
                    // A clear fill alone isn't hit-tested: the content shape on the label makes the sector tappable.
                    sector
                        .fill(.clear)
                        .contentShape(sector)
                }
                .buttonStyle(.plain)
                .contentShape(sector)
                .accessibilityLabel(item.name)
                .accessibilityValue(item.accessibilityValue)
                .accessibilityAddTraits(item.id == selectedSliceId ? .isSelected : [])
                // VoiceOver and UI tests activate the slice in the middle of its ring, not the frame's center.
                .screenReaderTapPoint(sector.midPoint(in: rect))
                .accessibilityIdentifier(item.accessibilityIdentifier)
            }
        }
    }
    #endif

    /// The slice's full-size part of the ring, without the gap: what a tap on the slice can hit.
    func ringPart(of item: Item) -> DonutSectorShape {
        let range = sliceRanges[item.id] ?? 0...0
        return DonutSectorShape(
            startFraction: range.lowerBound,
            endFraction: range.upperBound,
            innerRadiusRatio: Constants.innerRadiusRatio
        )
    }

    func captionText(_ text: String) -> some View {
        Text(text)
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
            .lineLimit(1)
            .minimumScaleFactor(Constants.centerMinimumScale)
    }

    /// The largest form that fits inside the hole with some padding.
    ///
    /// Full at title size, full at row size, then compact (shrinking as a last resort).
    func centerAmount(_ text: String, compact: String) -> some View {
        ViewThatFits(in: .horizontal) {
            amountText(text, font: AppFonts.amountTitle2)
            amountText(text, font: AppFonts.amountRow)
            amountText(compact, font: AppFonts.amountRow)
                .minimumScaleFactor(Constants.centerMinimumScale)
        }
    }

    func amountText(_ text: String, font: Font) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(AppColors.Text.primary)
            .lineLimit(1)
    }
}

/// Palette lookups shared by the donut, the category rows and the line chart.
enum OverviewChartColors {
    // MARK: - Public Methods

    /// The slice or share bar color: a palette hue, or Other for `nil`.
    static func slice(colorIndex: Int?) -> Color {
        colorIndex.map(AppColors.Chart.color(at:)) ?? AppColors.Chart.other
    }

    static func color(for line: TrendLine) -> Color {
        switch line {
        case .income: AppColors.Chart.color(at: Constants.incomeIndex)
        case .expense: AppColors.Chart.color(at: Constants.expenseIndex)
        case .cashFlow: AppColors.Chart.color(at: Constants.cashFlowIndex)
        case .balance: AppColors.Chart.color(at: Constants.balanceIndex)
        }
    }

    // MARK: - Constants

    /// Palette positions from the mockups: green, orange, blue and purple.
    private enum Constants {
        static let incomeIndex = 0
        static let expenseIndex = 3
        static let cashFlowIndex = 1
        static let balanceIndex = 5
    }
}
