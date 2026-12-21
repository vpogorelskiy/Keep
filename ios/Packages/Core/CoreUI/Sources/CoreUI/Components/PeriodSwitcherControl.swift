import Assets
import CoreDomain
import SwiftUI

/// The period switcher of Transactions and Overview.
///
/// The arrows, the period menu (the stepping periods, a divider, then Custom and All time, with a checkmark
/// on the selected one) and the Custom popover anchored to the switcher (Penpot "Transactions — Period Menu"
/// / "— Custom Period").
///
/// The capsule hugs its content; a title too long for the available width shrinks to fit.
public struct PeriodSwitcherControl: View {
    // MARK: - Constructors

    /// - Parameter minWidth: The smallest capsule width while the arrows show (keeps a short title
    ///   from making a tiny switcher).
    public init(
        viewModel: DateSwitcherViewModel,
        previousLabel: String,
        nextLabel: String,
        identifiers: PeriodSwitcher.Identifiers,
        minWidth: CGFloat? = nil
    ) {
        self.viewModel = viewModel
        self.previousLabel = previousLabel
        self.nextLabel = nextLabel
        self.identifiers = identifiers
        self.minWidth = minWidth
    }

    // MARK: - UI Structure

    public var body: some View {
        // Read while `body` runs: the presenter calls back outside it, where `@State` isn't installed.
        let state = pickerState
        ViewThatFits(in: .horizontal) {
            switcher
                .fixedSize(horizontal: true, vertical: false)
            switcher
        }
        #if os(Android)
        // SkipUI has no popover outside tab content, so Custom is a sheet on Android.
        .sheet(isPresented: Bindable(viewModel).isCustomPickerPresented) {
            customPopover(state: state)
                .presentationDetents([.medium, .large])
        }
        #else
        .background(
            // A tap outside the popover closes an open calendar first, then the popover.
            PopoverPresenter(
                isPresented: Bindable(viewModel).isCustomPickerPresented,
                canDismiss: { state.openField == nil },
                onDismissAttempt: { state.openField = nil },
                content: { customPopover(state: state) }
            )
        )
        #endif
        .onChange(of: viewModel.isCustomPickerPresented) { _, isPresented in
            if !isPresented { state.openField = nil }
        }
    }

    private var switcher: some View {
        PeriodSwitcher(
            title: viewModel.formattedDate,
            titleAccessibilityLabel: viewModel.accessibilityTitle,
            previousLabel: previousLabel,
            nextLabel: nextLabel,
            showsArrows: viewModel.showsArrows,
            identifiers: identifiers,
            onPrevious: { viewModel.navigateDate(direction: -1) },
            onNext: { viewModel.navigateDate(direction: 1) },
            titleMenu: { menuContent }
        )
        .frame(minWidth: viewModel.showsArrows ? minWidth : nil)
    }

    @ViewBuilder private var menuContent: some View {
        let stepping = viewModel.availablePeriods.filter(\.isNavigable)
        let ranges = viewModel.availablePeriods.filter { !$0.isNavigable }
        ForEach(stepping, id: \.self) { period in
            option(period)
        }
        if !stepping.isEmpty, !ranges.isEmpty {
            Divider()
        }
        ForEach(ranges, id: \.self) { period in
            option(period)
        }
    }

    // MARK: - Private Variables

    @State private var pickerState = CustomPeriodPickerState()
    @Environment(\.locale)
    private var locale
    @Environment(\.timeZone)
    private var timeZone
    private let viewModel: DateSwitcherViewModel
    private let previousLabel: String
    private let nextLabel: String
    private let identifiers: PeriodSwitcher.Identifiers
    private let minWidth: CGFloat?
}

// MARK: - Private Methods

private extension PeriodSwitcherControl {
    /// Built in its own hosting controller, so the environment it reads is passed on here.
    func customPopover(state: CustomPeriodPickerState) -> some View {
        let initial = viewModel.customPickerInitialRange
        return CustomPeriodPopover(
            state: state,
            initialStart: initial.start,
            initialEnd: initial.end,
            onCancel: { viewModel.isCustomPickerPresented = false },
            onApply: { start, end in viewModel.selectCustom(start: start, end: end) }
        )
        #if !os(Android)
        .environment(\.calendar, viewModel.calendar)
        #endif
        .environment(\.locale, locale)
        .environment(\.timeZone, timeZone)
    }

    /// A toggle shows the menu's checkmark. Choosing the selected Custom again reopens its popover.
    func option(_ period: DatePeriod) -> some View {
        Toggle(
            period.localizedName,
            isOn: Binding(
                get: { viewModel.currentPeriodType == period },
                set: { _ in viewModel.selectPeriodType(period) }
            )
        )
        .accessibilityIdentifier(UITestIdentifiers.PeriodSwitcher.option(period.rawValue))
    }
}

// MARK: - Custom Period Picker State

/// Which of the Custom popover's calendars is open. Shared with `PopoverPresenter`: while one is open,
/// a tap outside the popover closes the calendar instead of the popover.
@MainActor
@Observable
final class CustomPeriodPickerState {
    enum Field {
        case from
        case to
    }

    // MARK: - Public Variables

    var openField: Field?
}

// MARK: - Custom Period Popover

#if os(Android)
/// From and To with OK and Cancel.
///
/// SkipUI has no graphical or range-limited date picker, so each day is picked in Material's dialog.
/// A start after the end is swapped when applied.
struct CustomPeriodPopover: View {
    // MARK: - Constructors

    init(
        state: CustomPeriodPickerState,
        initialStart: Date,
        initialEnd: Date,
        onCancel: @escaping () -> Void,
        onApply: @escaping (_ start: Date, _ end: Date) -> Void
    ) {
        _start = State(initialValue: initialStart)
        _end = State(initialValue: initialEnd)
        self.onCancel = onCancel
        self.onApply = onApply
    }

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: Spacing.md) {
            DatePicker(Strings.Common.periodFrom, selection: $start, displayedComponents: .date)
            DatePicker(Strings.Common.periodTo, selection: $end, displayedComponents: .date)
            HStack {
                Button(Strings.Common.ok) {
                    onApply(start, end)
                }
                .fontWeight(.semibold)
                Spacer()
                Button(Strings.Common.cancel, action: onCancel)
            }
            .foregroundStyle(AppColors.accent)
        }
        .font(AppFonts.body)
        .padding(Spacing.lg)
    }

    // MARK: - Private Variables

    @State private var start: Date
    @State private var end: Date
    private let onCancel: () -> Void
    private let onApply: (_ start: Date, _ end: Date) -> Void
}
#else
/// From and To rows with OK and Cancel. A row's date opens a calendar under it, inside the popover;
/// each calendar's range ends at the other row's day, so the start can't follow the end, and a single
/// day is allowed. A tap on the rows outside the calendar closes it.
struct CustomPeriodPopover: View {
    // MARK: - Constructors

    init(
        state: CustomPeriodPickerState,
        initialStart: Date,
        initialEnd: Date,
        onCancel: @escaping () -> Void,
        onApply: @escaping (_ start: Date, _ end: Date) -> Void
    ) {
        self.state = state
        _start = State(initialValue: initialStart)
        _end = State(initialValue: initialEnd)
        self.onCancel = onCancel
        self.onApply = onApply
    }

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: 0) {
            row(.from, title: Strings.Common.periodFrom, date: start, identifier: UITestIdentifiers.PeriodSwitcher.customFrom)
            if state.openField == .from {
                calendar(selection: $start, in: ...end)
            }
            Divider()
                .padding(.leading, Spacing.md)
            row(.to, title: Strings.Common.periodTo, date: end, identifier: UITestIdentifiers.PeriodSwitcher.customTo)
            if state.openField == .to {
                calendar(selection: $end, in: start...)
            }
            Divider()
            buttons
        }
        .font(AppFonts.body)
        .frame(width: Constants.width)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) {
            // VoiceOver's escape closes an open calendar first, as a tap outside does.
            if state.openField != nil {
                state.openField = nil
            } else {
                onCancel()
            }
        }
        .accessibilityIdentifier(UITestIdentifiers.PeriodSwitcher.customPopover)
    }

    private var buttons: some View {
        HStack {
            Button(Strings.Common.ok) {
                onApply(start, end)
            }
            .fontWeight(.semibold)
            .accessibilityIdentifier(UITestIdentifiers.PeriodSwitcher.customApply)
            Spacer()
            Button(Strings.Common.cancel, action: onCancel)
                .accessibilityIdentifier(UITestIdentifiers.PeriodSwitcher.customCancel)
        }
        .foregroundStyle(AppColors.accent)
        .frame(minHeight: Constants.footerHeight)
        .padding(.horizontal, Spacing.lg)
    }

    // MARK: - Private Variables

    @State private var start: Date
    @State private var end: Date
    private let state: CustomPeriodPickerState
    private let onCancel: () -> Void
    private let onApply: (_ start: Date, _ end: Date) -> Void

    // MARK: - Constants

    private enum Constants {
        /// Room for the graphical calendar.
        static let width: CGFloat = 320
        static let rowHeight: CGFloat = 52
        static let footerHeight: CGFloat = 50
        static let pillCornerRadius: CGFloat = 6
        static let pillVerticalPadding: CGFloat = 6
    }
}

// MARK: - Private Methods

private extension CustomPeriodPopover {
    /// "From" and the date as a pill; the pill opens or closes the row's calendar, the rest of the row
    /// closes any open calendar.
    func row(
        _ field: CustomPeriodPickerState.Field,
        title: String,
        date: Date,
        identifier: String
    ) -> some View {
        let isOpen = state.openField == field
        return HStack {
            Text(title)
                .foregroundStyle(AppColors.Text.primary)
            Spacer()
            Button {
                state.openField = isOpen ? nil : field
            } label: {
                Text(date, format: Date.FormatStyle(date: .abbreviated, time: .omitted))
                    .foregroundStyle(isOpen ? AppColors.accent : AppColors.Text.primary)
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, Constants.pillVerticalPadding)
                    .background(
                        isOpen ? AppColors.accentSoft : AppColors.Background.iconContainer,
                        in: RoundedRectangle(cornerRadius: Constants.pillCornerRadius)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(Text(date, format: Date.FormatStyle(date: .long, time: .omitted)))
            .accessibilityAddTraits(isOpen ? .isSelected : [])
            .accessibilityIdentifier(identifier)
        }
        .frame(minHeight: Constants.rowHeight)
        .padding(.horizontal, Spacing.md)
        .contentShape(Rectangle())
        .onTapGesture {
            state.openField = nil
        }
    }

    /// Takes the popover's spare height (the calendar asks for six weeks of rows), so OK and Cancel
    /// stay at the bottom.
    func calendar(selection: Binding<Date>, in range: PartialRangeThrough<Date>) -> some View {
        DatePicker("", selection: selection, in: range, displayedComponents: .date)
            .datePickerStyle(.graphical)
            .labelsHidden()
            .padding(.horizontal, Spacing.xs)
            .frame(maxHeight: .infinity, alignment: .top)
    }

    /// Takes the popover's spare height (the calendar asks for six weeks of rows), so OK and Cancel
    /// stay at the bottom.
    func calendar(selection: Binding<Date>, in range: PartialRangeFrom<Date>) -> some View {
        DatePicker("", selection: selection, in: range, displayedComponents: .date)
            .datePickerStyle(.graphical)
            .labelsHidden()
            .padding(.horizontal, Spacing.xs)
            .frame(maxHeight: .infinity, alignment: .top)
    }
}
#endif
