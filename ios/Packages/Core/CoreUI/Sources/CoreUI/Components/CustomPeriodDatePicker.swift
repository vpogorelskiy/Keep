#if canImport(SkipFuse)
import SkipFuse
#endif
import Assets
import SwiftUI

#if os(Android)
/// Picks the first and last day of a custom period in Material's date range picker.
///
/// OK stays disabled until both days are chosen.
struct CustomPeriodDatePicker: View {
    // MARK: - Constructors

    init(
        calendar: Calendar,
        initialStart: Date,
        initialEnd: Date,
        onCancel: @escaping () -> Void,
        onApply: @escaping (_ start: Date, _ end: Date) -> Void
    ) {
        _start = State(initialValue: MaterialDay.milliseconds(for: initialStart, in: calendar))
        _end = State(initialValue: MaterialDay.milliseconds(for: initialEnd, in: calendar))
        self.calendar = calendar
        self.onCancel = onCancel
        self.onApply = onApply
    }

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(Strings.Common.cancel, action: onCancel)
                    .accessibilityIdentifier(UITestIdentifiers.PeriodSwitcher.customCancel)
                Spacer()
                Button(Strings.Common.ok) {
                    guard let start, let end else { return }
                    onApply(
                        MaterialDay.date(fromMilliseconds: start, in: calendar),
                        MaterialDay.date(fromMilliseconds: end, in: calendar)
                    )
                }
                .fontWeight(.semibold)
                .disabled(start == nil || end == nil)
                .accessibilityIdentifier(UITestIdentifiers.PeriodSwitcher.customApply)
            }
            .font(AppFonts.body)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            ComposeView {
                DateRangePickerComposer(
                    initialStart: start ?? 0,
                    initialEnd: end ?? 0,
                    firstWeekday: calendar.firstWeekday
                ) { start, end in
                    self.start = start
                    self.end = end
                }
            }
            // The months scroll in the height that is left; unbounded, they push the buttons off the sheet.
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: - Private Variables

    /// The chosen days as Material names them (``MaterialDay``).
    @State private var start: Int64?
    @State private var end: Int64?
    private let calendar: Calendar
    private let onCancel: () -> Void
    private let onApply: (_ start: Date, _ end: Date) -> Void
}
#endif

#if SKIP
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.DatePickerDefaults
import androidx.compose.material3.DateRangePicker
import androidx.compose.material3.DateRangePickerState
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration

/// Material's date range picker, starting its weeks on `firstWeekday` (1 is Sunday, as in `Calendar`).
struct DateRangePickerComposer: ContentComposer {
    let initialStart: Int64
    let initialEnd: Int64
    let firstWeekday: Int
    let onChange: (Int64?, Int64?) -> Void

    // The generated memberwise bridge passes the closure as non-escaping.
    init(
        initialStart: Int64,
        initialEnd: Int64,
        firstWeekday: Int,
        onChange: @escaping (Int64?, Int64?) -> Void
    ) {
        self.initialStart = initialStart
        self.initialEnd = initialEnd
        self.firstWeekday = firstWeekday
        self.onChange = onChange
    }

    // SKIP INSERT: @OptIn(ExperimentalMaterial3Api::class)
    @Composable
    func Compose(context: ComposeContext) { // swiftlint:disable:this identifier_name
        let deviceLocale = LocalConfiguration.current.locales[0]
        let state = remember {
            DateRangePickerState(
                locale: MaterialWeek.locale(deviceLocale, firstWeekday: firstWeekday),
                initialSelectedStartDateMillis: initialStart,
                initialSelectedEndDateMillis: initialEnd
            )
        }
        LaunchedEffect(state.selectedStartDateMillis, state.selectedEndDateMillis) {
            onChange(state.selectedStartDateMillis, state.selectedEndDateMillis)
        }
        DateRangePicker(
            state: state,
            modifier: context.modifier.fillMaxWidth(),
            title: nil,
            showModeToggle: false,
            colors: DatePickerDefaults.colors(
                containerColor: MaterialTheme.colorScheme.surfaceContainerLow,
                headlineContentColor: MaterialTheme.colorScheme.onSurface,
                dayInSelectionRangeContainerColor: MaterialTheme.colorScheme.primaryContainer,
                dayInSelectionRangeContentColor: MaterialTheme.colorScheme.onSurface
            )
        )
    }
}
#endif
