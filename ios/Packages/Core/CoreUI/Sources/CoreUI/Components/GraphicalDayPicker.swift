#if canImport(SkipFuse)
import SkipFuse
#endif
import SwiftUI

/// A month calendar to pick one day in, keeping the time of day.
///
/// Its weeks start on the app's first weekday: SwiftUI's calendar from the environment, on Android the one set
/// with `environmentCalendar(_:)`.
public struct GraphicalDayPicker: View {
    // MARK: - Constructors

    public init(
        _ title: String,
        selection: Binding<Date>
    ) {
        self.title = title
        _selection = selection
    }

    // MARK: - UI Structure

    public var body: some View {
        #if os(Android)
        ComposeView {
            DayPickerComposer(
                initialDay: MaterialDay.milliseconds(for: selection, in: calendar),
                firstWeekday: calendar.firstWeekday
            ) { day in
                guard day != MaterialDay.milliseconds(for: selection, in: calendar) else { return }
                selection = MaterialDay.date(selection, movedToMilliseconds: day, in: calendar)
            }
        }
        // The sheet is taller than the calendar, and SkipUI would centre it.
        .frame(maxHeight: .infinity, alignment: .top)
        #else
        DatePicker(title, selection: $selection, displayedComponents: [.date])
            .datePickerStyle(.graphical)
        #endif
    }

    // MARK: - Private Variables

    @Binding private var selection: Date
    private let title: String
    #if os(Android)
    @Environment(\.pickerCalendar)
    private var calendar
    #endif
}

#if SKIP
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDefaults
import androidx.compose.material3.DatePickerState
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration

/// Material's month calendar, starting its weeks on `firstWeekday` (1 is Sunday, as in `Calendar`).
struct DayPickerComposer: ContentComposer {
    let initialDay: Int64
    let firstWeekday: Int
    let onChange: (Int64) -> Void

    // The generated memberwise bridge passes the closure as non-escaping.
    init(
        initialDay: Int64,
        firstWeekday: Int,
        onChange: @escaping (Int64) -> Void
    ) {
        self.initialDay = initialDay
        self.firstWeekday = firstWeekday
        self.onChange = onChange
    }

    // SKIP INSERT: @OptIn(ExperimentalMaterial3Api::class)
    @Composable
    func Compose(context: ComposeContext) { // swiftlint:disable:this identifier_name
        let deviceLocale = LocalConfiguration.current.locales[0]
        let state = remember {
            DatePickerState(
                locale: MaterialWeek.locale(deviceLocale, firstWeekday: firstWeekday),
                initialSelectedDateMillis: initialDay
            )
        }
        LaunchedEffect(state.selectedDateMillis) {
            if let day = state.selectedDateMillis {
                onChange(day)
            }
        }
        androidx.compose.material3.DatePicker(
            state: state,
            modifier: context.modifier.fillMaxWidth(),
            title: nil,
            headline: nil,
            showModeToggle: false,
            colors: DatePickerDefaults.colors(containerColor: MaterialTheme.colorScheme.surfaceContainerLow)
        )
    }
}
#endif
