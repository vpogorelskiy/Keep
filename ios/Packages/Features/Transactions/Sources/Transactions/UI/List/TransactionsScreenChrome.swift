import Assets
import CoreUI
import SwiftUI

// MARK: - Scroll Offset

/// Reports how far a scroll view is scrolled from its top: 0 at rest, growing as content moves up.
///
/// `onScrollGeometryChange` is iOS 18+; on iOS 17 the offset stays `nil` and the screen falls back
/// to comparing the summary card with its resting position.
struct ScrollOffsetReader: ViewModifier {
    let onChange: (CGFloat) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, newValue in
                onChange(newValue)
            }
        } else {
            content
        }
    }
}

// MARK: - Collapse Tracker

/// Turns the scroll position into the title's collapse progress: 0 while the summary card is
/// visible, 1 once it has scrolled under the navigation bar.
///
/// The measurements change on every scroll frame, so they live here rather than in the screen's
/// state; `progress` is rounded and written only when it changes, so only the title re-renders,
/// and only during the cross-fade.
@MainActor
@Observable
final class CollapseTracker {
    private(set) var progress: CGFloat = 0

    /// How far the list is scrolled from the top (0 at rest). iOS 18+ only; `nil` on iOS 17.
    @ObservationIgnored var scrollOffset: CGFloat? = CollapseTracker.initialScrollOffset {
        didSet { update() }
    }

    // SkipUI reports the offset only once the list moves, and the iOS 17 fallback misreads the first layout.
#if os(Android)
    private static let initialScrollOffset: CGFloat? = 0
#else
    private static let initialScrollOffset: CGFloat? = nil
#endif

    /// The summary card in the header row's own coordinates (its distance from the top of the list).
    @ObservationIgnored var cardFrame: CGRect = .zero {
        didSet { update() }
    }

    /// False once the header row scrolls out of the list and stops reporting its frame.
    @ObservationIgnored var isHeaderVisible = true {
        didSet { update() }
    }

    /// iOS 17 fallback: the card's global position at rest (first reading) and now.
    @ObservationIgnored private var restingCardMinY: CGFloat?
    @ObservationIgnored private var currentCardMinY: CGFloat = 0

    func cardGlobalMinYChanged(_ minY: CGFloat) {
        if restingCardMinY == nil { restingCardMinY = minY }
        currentCardMinY = minY
        update()
    }

    private func update() {
        let rounded = (rawProgress * Constants.progressStepCount).rounded() / Constants.progressStepCount
        if rounded != progress { progress = rounded }
    }

    private var rawProgress: CGFloat {
        guard isHeaderVisible else { return 1 }
        guard cardFrame.height > 0 else { return 0 }
        let hidden: CGFloat
        if let scrollOffset {
            hidden = scrollOffset - cardFrame.minY
        } else if let restingCardMinY {
            hidden = restingCardMinY - currentCardMinY - cardFrame.minY
        } else {
            return 0
        }
        let progress = hidden / (cardFrame.height * Constants.hiddenCardShareAtFullCollapse)
        return min(max(progress, 0), 1)
    }

    private enum Constants {
        static let hiddenCardShareAtFullCollapse: CGFloat = 0.75
        static let progressStepCount: CGFloat = 50
    }
}

// MARK: - Period Switcher

/// The period switcher of the list.
struct TransactionsPeriodSwitcher: View {
    let viewModel: DateSwitcherViewModel

    var body: some View {
        PeriodSwitcherControl(
            viewModel: viewModel,
            previousLabel: Strings.Transactions.periodPrevious,
            nextLabel: Strings.Transactions.periodNext,
            identifiers: PeriodSwitcher.Identifiers(
                title: UITestIdentifiers.Transactions.dateSwitcher,
                previous: UITestIdentifiers.Transactions.dateSwitcherPrevious,
                next: UITestIdentifiers.Transactions.dateSwitcherNext
            )
        )
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Navigation Title

/// "Transactions" while the summary card is visible; the period and its total once the card has
/// scrolled under the navigation bar. The two cross-fade with the scroll position. Tapping the
/// collapsed title scrolls back to the top.
struct TransactionsNavigationTitle: View {
    let dateSwitcherViewModel: DateSwitcherViewModel
    let tracker: CollapseTracker
    let title: String
    let total: String
    /// Search keeps the plain title.
    let isSearchActive: Bool
    let onScrollToTop: () -> Void

    private var progress: CGFloat {
        isSearchActive ? 0 : tracker.progress
    }

    var body: some View {
        if progress > Constants.collapsedTitleTappableProgress {
            Button(action: onScrollToTop) {
                content
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Strings.Transactions.collapsedTitleAccessibility(
                period: dateSwitcherViewModel.accessibilityTitle,
                total: total
            ))
            .accessibilityHint(Strings.Transactions.scrollToTopHint)
            .accessibilityIdentifier(UITestIdentifiers.Transactions.navigationTitle)
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(title)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(UITestIdentifiers.Transactions.navigationTitle)
        }
    }

    private var content: some View {
        ZStack(alignment: Constants.alignment) {
            Text(title)
                .font(Constants.titleFont)
                .foregroundStyle(AppColors.Text.primary)
                .opacity(1 - progress)
                .offset(y: -Constants.titleSlideDistance * progress)
            VStack(alignment: Constants.alignment.horizontal, spacing: 0) {
                Text(dateSwitcherViewModel.formattedDate)
                    .font(AppFonts.caption)
                    .foregroundStyle(AppColors.Text.secondary)
                Text(total)
                    .font(AppFonts.headline)
                    .monospacedDigit()
                    .foregroundStyle(AppColors.Text.primary)
            }
            .opacity(progress)
            .offset(y: Constants.titleSlideDistance * (1 - progress))
        }
        .lineLimit(1)
        .contentShape(Rectangle())
    }

    private enum Constants {
        static let titleSlideDistance: CGFloat = 8
        /// Material's bar starts its title at the leading edge, in a larger and lighter style.
        #if os(Android)
        static let alignment: Alignment = .leading
        static let titleFont: Font = .title2
        #else
        static let alignment: Alignment = .center
        static let titleFont = AppFonts.headline
        #endif
        static let collapsedTitleTappableProgress: CGFloat = 0.5
    }
}
