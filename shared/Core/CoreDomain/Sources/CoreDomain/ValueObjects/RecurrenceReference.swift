import Foundation

/// Which occurrence of which recurring rule a draft stands for.
///
/// So the rule's drafts can be found and removed together (rule deleted, made private elsewhere) and a
/// deleted draft becomes a skip.
public struct RecurrenceReference: Hashable, Sendable {
    // MARK: - Public Variables

    public let ruleId: String
    public let occurrenceDay: CalendarDay

    // MARK: - Constructors

    public init(
        ruleId: String,
        occurrenceDay: CalendarDay
    ) {
        self.ruleId = ruleId
        self.occurrenceDay = occurrenceDay
    }
}
