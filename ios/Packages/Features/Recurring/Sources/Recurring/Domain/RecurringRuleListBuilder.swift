import CoreDomain
import Foundation
import RecurringApi

/// Builds the rules list from the rules (they are few, so this runs in Swift, not SQL).
enum RecurringRuleListBuilder {
    // MARK: - Public Methods

    static func list(
        of rules: [RecurringRule],
        today: CalendarDay
    ) -> RecurringRuleList {
        let items = rules.map { item(for: $0, today: today) }
        let active = items
            .filter { $0.status != .ended }
            .sorted(by: isListedBeforeActive)
        let ended = items
            .filter { $0.status == .ended }
            .sorted(by: isListedBeforeEnded)
        return RecurringRuleList(active: active, ended: ended)
    }

    static func item(
        for rule: RecurringRule,
        today: CalendarDay
    ) -> RecurringRuleListItem {
        guard rule.isSupported else {
            return RecurringRuleListItem(rule: rule, status: .unsupported, nextOccurrence: nil)
        }
        guard !rule.isEnded(asOf: today) else {
            return RecurringRuleListItem(rule: rule, status: .ended, nextOccurrence: nil)
        }
        return RecurringRuleListItem(rule: rule, status: .active, nextOccurrence: nextOccurrence(of: rule, today: today))
    }

    /// The first occurrence on or after today and `generateFrom` that isn't skipped; nil when the
    /// schedule has none left.
    static func nextOccurrence(
        of rule: RecurringRule,
        today: CalendarDay
    ) -> CalendarDay? {
        guard let schedule = rule.schedule, !rule.isEnded(asOf: today) else { return nil }
        var day = max(today, rule.generateFrom)
        for _ in 0..<Constants.maxSkippedDaysInARow {
            guard let next = schedule.nextOccurrence(onOrAfter: day) else { return nil }
            guard rule.skippedDates.contains(next) else { return next }
            day = next.adding(days: 1)
        }
        return nil
    }

    // MARK: - Constants

    private enum Constants {
        /// More skipped occurrences in a row than skipped days can exist (one per skipped draft); a
        /// bound for the loop only.
        static let maxSkippedDaysInARow = 1_000
    }
}

// MARK: - Private Methods

private extension RecurringRuleListBuilder {
    /// Active rules by next date; rules without one (unsupported, no day left) after them; ties by name.
    static func isListedBeforeActive(
        _ lhs: RecurringRuleListItem,
        _ rhs: RecurringRuleListItem
    ) -> Bool {
        switch (lhs.nextOccurrence, rhs.nextOccurrence) {
        case let (left?, right?) where left != right:
            return left < right
        case (.some, nil):
            return true
        case (nil, .some):
            return false
        default:
            return isListedBeforeByName(lhs, rhs)
        }
    }

    /// Ended rules, the most recently ended first.
    static func isListedBeforeEnded(
        _ lhs: RecurringRuleListItem,
        _ rhs: RecurringRuleListItem
    ) -> Bool {
        guard let left = lhs.rule.endDate, let right = rhs.rule.endDate, left != right else {
            return isListedBeforeByName(lhs, rhs)
        }
        return left > right
    }

    static func isListedBeforeByName(
        _ lhs: RecurringRuleListItem,
        _ rhs: RecurringRuleListItem
    ) -> Bool {
        let order = lhs.rule.description.localizedStandardCompare(rhs.rule.description)
        return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
    }
}
