import Assets
import CoreDomain
import Foundation

/// Texts that describe a recurring schedule: the ↻ control, the Repeat sheet, recurring
/// drafts and the Recurring list. Every text is localized and plural-aware; dates and ordinals follow
/// `locale`. The Recurring package adds the texts only its screens use.
public enum RepeatFormatting {
    // MARK: - Public Methods

    /// "Daily", "Weekly", "Monthly", "Yearly": the Repeat menu's options. Nil for a frequency from a
    /// newer app.
    public static func frequencyName(_ frequency: RecurrenceFrequency) -> String? {
        switch frequency {
        case .daily: Strings.Common.repeatDaily
        case .weekly: Strings.Common.repeatWeekly
        case .monthly: Strings.Common.repeatMonthly
        case .yearly: Strings.Common.repeatYearly
        case .unsupported: nil
        }
    }

    /// "Monthly" for an interval of 1, "Every 2 weeks" otherwise: the ↻ control, a recurring draft's
    /// subtitle. Nil for a frequency from a newer app.
    public static func frequencyText(
        _ frequency: RecurrenceFrequency,
        interval: Int
    ) -> String? {
        guard interval > 1 else { return frequencyName(frequency) }
        return switch frequency {
        case .daily: Strings.Common.repeatEveryDays(interval)
        case .weekly: Strings.Common.repeatEveryWeeks(interval)
        case .monthly: Strings.Common.repeatEveryMonths(interval)
        case .yearly: Strings.Common.repeatEveryYears(interval)
        case .unsupported: nil
        }
    }
}
