import CoreDomain
import Foundation

extension RecurringRule {
    /// The transaction this rule makes on `day`, with the occurrence id (`occurrenceId(on:)`).
    ///
    /// It falls at the time of day the rule was made (the rule keeps no start time), in `timeZone`.
    /// Its `createdAt`/`updatedAt` are that moment too, so an automatic transaction written by two
    /// devices in the same time zone has identical content. Any amount gives a zero amount and Any
    /// account an empty account, which a draft accepts (like a Siri draft whose account wasn't known).
    func occurrenceTransaction(
        on day: CalendarDay,
        isDraft: Bool,
        createdBy: String?,
        timeZone: TimeZone
    ) -> Transaction {
        let isIncome = type == .income
        let amount = self.amount ?? .zero
        let accountId = self.accountId ?? ""
        let date = Self.moment(on: day, timeOf: createdAt, in: timeZone)
        return Transaction(
            id: occurrenceId(on: day),
            type: type.transactionType ?? .expense,
            fromAmount: isIncome ? .zero : amount,
            toAmount: isIncome ? amount : .zero,
            fromAccountId: isIncome ? "" : accountId,
            toAccountId: isIncome ? accountId : "",
            categoryId: categoryId,
            description: description.isEmpty ? nil : description,
            date: date,
            tags: tags,
            isDraft: isDraft,
            createdBy: createdBy,
            createdAt: date,
            updatedAt: date
        )
    }
}

// MARK: - Private Methods

private extension RecurringRule {
    static func moment(
        on day: CalendarDay,
        timeOf reference: Date,
        in timeZone: TimeZone
    ) -> Date {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        let start = day.startDate(in: gregorian)
        let time = gregorian.dateComponents([.hour, .minute, .second], from: reference)
        // A time skipped by a DST change has no moment: the start of the day stands in.
        return gregorian.date(
            bySettingHour: time.hour ?? 0,
            minute: time.minute ?? 0,
            second: time.second ?? 0,
            of: start
        ) ?? start
    }
}
