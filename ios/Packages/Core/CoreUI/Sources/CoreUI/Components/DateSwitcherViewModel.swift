import Assets
#if canImport(Combine)
import Combine
#else
import OpenCombine
import OpenCombineDispatch
#endif
import CoreDomain
import Foundation
import Observation
import SwiftUI

/// State and actions of the period switcher (`PeriodSwitcher`, `PeriodSwitcherControl`).
@MainActor
@Observable
public final class DateSwitcherViewModel {
    // MARK: - Public Variables

    /// The currently selected period (reactive).
    public var selectedPeriod: SelectedPeriod {
        didSet {
            rebuildTitle()
            onPeriodChange?(selectedPeriod)
        }
    }
    /// Called after every write of ``selectedPeriod``, also one that leaves it unchanged.
    ///
    /// The screen that owns the switcher sets it to reload for the new period.
    @ObservationIgnored public var onPeriodChange: ((SelectedPeriod) -> Void)?
    /// The switcher's title: a day, a month, a year, or a range of days.
    public private(set) var formattedDate: String = ""
    /// VoiceOver's reading of the title: a range reads "from X to Y".
    public private(set) var accessibilityTitle: String = ""
    /// Whether the Custom popover is shown. Set by choosing Custom in the menu.
    public var isCustomPickerPresented = false
    /// The dates of the earliest and the latest transaction, for All time; `nil` when there are none.
    ///
    /// Set by the owning screen whenever it loads All time.
    public var allTimeBounds: DateInterval? {
        didSet { rebuildTitle() }
    }

    /// Available period types to choose from.
    public let availablePeriods: [DatePeriod]

    /// Day, Week, Month and Year step with the arrows; Custom and All time have none.
    public var showsArrows: Bool {
        selectedPeriod.isNavigable
    }

    /// The calendar weeks are computed with (the app's first day of the week).
    public var calendar: Calendar {
        periodCalendar.current()
    }

    /// The range the switcher shows (`SelectedPeriod.resolvedRange`); `nil` for All time without data.
    public var displayedRange: (Date, Date)? {
        selectedPeriod.resolvedRange(allTimeBounds: allTimeBounds, now: now(), calendar: calendar)
    }

    /// The days the Custom pickers open on: the current custom range, else the displayed period
    /// (today for All time without data).
    public var customPickerInitialRange: (start: Date, end: Date) {
        if case let .custom(start, end) = selectedPeriod {
            return (start, end)
        }
        let today = calendar.startOfDay(for: now())
        guard let range = displayedRange else { return (today, today) }
        return (calendar.startOfDay(for: range.0), calendar.startOfDay(for: range.1))
    }

    /// Gets the current period type.
    public var currentPeriodType: DatePeriod {
        selectedPeriod.kind
    }

    // MARK: - Constructors

    /// Creates a DateSwitcherViewModel
    /// - Parameters:
    ///   - selectedPeriod: The initial selected period
    ///   - periodFormatter: Formats the period title; re-applied whenever it reports a change
    ///   - calendar: The calendar weeks follow; a change rebases a selected week onto it
    ///   - availablePeriods: Period kinds offered by the switcher's menu
    ///   - now: The current moment (tests pass a fixed one)
    public init(
        selectedPeriod: SelectedPeriod,
        periodFormatter: DatePeriodFormatter = .standard,
        calendar: PeriodCalendar = .standard,
        availablePeriods: [DatePeriod] = [.day, .month, .year],
        now: @escaping () -> Date = Date.init
    ) {
        self.selectedPeriod = selectedPeriod
        self.availablePeriods = availablePeriods
        self.periodFormatter = periodFormatter
        self.periodCalendar = calendar
        self.now = now
        self.lastCalendar = calendar.current()
        rebuildTitle()

        periodFormatter.changes
            #if os(Android)
            .receive(on: DispatchQueue.main.ocombine)
            #else
            .receive(on: DispatchQueue.main)
            #endif
            .sink { [weak self] in
                self?.rebuildTitle()
            }
            .store(in: &cancellables)

        calendar.changes
            #if os(Android)
            .receive(on: DispatchQueue.main.ocombine)
            #else
            .receive(on: DispatchQueue.main)
            #endif
            .sink { [weak self] in
                self?.calendarDidChange()
            }
            .store(in: &cancellables)
    }

    // MARK: - Public Methods

    /// Navigates the date in the specified direction
    /// - Parameter direction: Positive for forward, negative for backward
    public func navigateDate(direction: Int) {
        guard selectedPeriod.isNavigable else { return }
        selectedPeriod = selectedPeriod.shifted(by: direction, calendar: calendar)
    }

    /// Selects a period type.
    ///
    /// Day, Week, Month and Year reset to the current one, All time shows everything, and Custom opens the
    /// popover (the period changes only on its OK).
    public func selectPeriodType(_ periodType: DatePeriod) {
        if periodType == .custom {
            isCustomPickerPresented = true
            return
        }
        selectedPeriod = .containing(now(), kind: periodType, calendar: calendar)
    }

    /// Applies the Custom popover's days as whole days (`SelectedPeriod.customDays`; a start after the
    /// end, which the pickers don't allow, is swapped).
    public func selectCustom(start: Date, end: Date) {
        selectedPeriod = .customDays(from: start, to: end, calendar: calendar)
        isCustomPickerPresented = false
    }

    // MARK: - Private Variables

    private let periodFormatter: DatePeriodFormatter
    private let periodCalendar: PeriodCalendar
    private let now: () -> Date
    /// The calendar the selected week was computed with, to rebase it when the calendar changes.
    @ObservationIgnored private var lastCalendar: Calendar
    @ObservationIgnored private var cancellables = Set<AnyCancellable>()
}

// MARK: - Private Methods

private extension DateSwitcherViewModel {
    func calendarDidChange() {
        let newCalendar = calendar
        let rebased = selectedPeriod.rebased(from: lastCalendar, to: newCalendar, now: now())
        lastCalendar = newCalendar
        if rebased != selectedPeriod {
            selectedPeriod = rebased
        } else {
            rebuildTitle()
        }
    }

    func rebuildTitle() {
        let calendar = calendar
        switch selectedPeriod {
        case .day(let date):
            formattedDate = periodFormatter.day(date)
            accessibilityTitle = formattedDate
        case let .month(month, year):
            formattedDate = periodFormatter.month(month, year)
            accessibilityTitle = formattedDate
        case .year(let year):
            formattedDate = String(year)
            accessibilityTitle = formattedDate
        case .week, .custom, .allTime:
            guard let range = displayedRange else {
                formattedDate = Strings.Common.periodAllTime
                accessibilityTitle = formattedDate
                return
            }
            formattedDate = periodFormatter.range(from: range.0, to: range.1, calendar: calendar)
            accessibilityTitle = periodFormatter.rangeAccessibilityLabel(from: range.0, to: range.1, calendar: calendar)
        }
    }
}
