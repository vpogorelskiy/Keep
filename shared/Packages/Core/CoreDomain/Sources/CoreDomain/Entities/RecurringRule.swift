import Foundation

/// A payment that repeats (rent, a subscription, a salary): the template of its transactions and when
/// they fall due. Its occurrences become drafts to confirm, or transactions when `addAutomatically`.
///
/// A rule is **private** (this device only, never in the document) or **shared** (in the space's
/// synced document, collection `RecurringRule`). The Codable form is the document's: it has no `scope`,
/// since everything in the document is shared, and decodes with `scope == .shared`
/// (`docs/contracts/sync-document.md`).
///
/// A rule written by a newer app (or a damaged file) may carry a type or frequency this version doesn't
/// know, an interval above `RecurrenceSchedule.maximumInterval`, or a day that isn't `yyyy-MM-dd`: it
/// still loads (`isSupported == false`, no `schedule`) and round-trips unchanged, except for skipped
/// days that aren't `yyyy-MM-dd` (dropped, see `droppedSkippedDays`), but isn't scheduled or edited
/// (it can be deleted).
public struct RecurringRule: Identifiable, Hashable, Sendable {
    // MARK: - Public Variables

    /// Where a rule is kept: this device or the space. It always follows `addAutomatically` ("Create as"): a draft rule is private, an
    /// automatic one shared (`validate()`, TransactionsApi `RecurringRuleScopePolicy`).
    public enum Scope: String, CaseIterable, Sendable {
        /// Kept on this device only: in the local store, never written to the document.
        case `private`
        /// Everyone in the space: kept in the synced document.
        case shared
    }

    /// The stored day fields, with their stored names.
    public enum DayField: String, CaseIterable, Sendable {
        case startDate, endDate, generateFrom
    }

    /// A rule's stored days (`yyyy-MM-dd` strings) parsed, shared by the document's decoder and the
    /// local store's reader. A day that doesn't parse is kept as `unreadable` (the rule then loads as
    /// unsupported) and its property gets a stand-in: the rule's creation day in UTC, or nil for the
    /// end date.
    public struct StoredDays: Sendable {
        // MARK: - Public Variables

        public let startDate: CalendarDay
        public let endDate: CalendarDay?
        public let generateFrom: CalendarDay
        public let unreadable: [DayField: String]

        // MARK: - Constructors

        public init(
            startDate: String,
            endDate: String?,
            generateFrom: String,
            createdAt: Date
        ) {
            var unreadable: [DayField: String] = [:]
            func parse(_ value: String, _ field: DayField) -> CalendarDay? {
                guard let day = CalendarDay(string: value) else {
                    unreadable[field] = value
                    return nil
                }
                return day
            }
            let standIn = CalendarDay(createdAt, in: Self.utc)
            self.startDate = parse(startDate, .startDate) ?? standIn
            self.endDate = endDate.flatMap { parse($0, .endDate) }
            self.generateFrom = parse(generateFrom, .generateFrom) ?? standIn
            self.unreadable = unreadable
        }

        // MARK: - Private Variables

        private static var utc: Calendar {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
            return calendar
        }
    }

    public let id: String
    public var scope: Scope
    public var type: RecurringRuleType
    /// Nil for Any amount (draft rules only): the user types the amount when confirming. An amount
    /// needs an account (its currency), so a rule without `accountId` has none.
    public var amount: Amount?
    /// The account an expense leaves or an income arrives in. Nil for Any account (draft rules only):
    /// the user picks it when confirming.
    public var accountId: String?
    /// Always set: every occurrence is filed under a category.
    public var categoryId: String
    /// The rule's name, also the occurrences' description.
    public var description: String
    public var tags: [String]
    /// `sharingUserName` of the member who made the rule; automatic transactions carry it.
    public var createdBy: String?
    public var frequency: RecurrenceFrequency
    /// Repeat every `interval` units of `frequency`; 1...`RecurrenceSchedule.maximumInterval`.
    public var interval: Int
    public var startDate: CalendarDay
    /// The last day an occurrence may fall on, inclusive. A rule past it is ended.
    public var endDate: CalendarDay?
    /// No occurrence before this day is generated.
    ///
    /// Set on create, and moved by an edit to the schedule or to any field of the occurrence id (type,
    /// amount, account, category), so a new or changed rule doesn't backfill the past.
    public var generateFrom: CalendarDay
    /// Occurrences become normal transactions instead of drafts ("Create as: Transaction"). Decides the
    /// scope: true requires `.shared` and an amount, false requires `.private`.
    public var addAutomatically: Bool
    /// Days whose occurrence was skipped (its draft deleted): never generated again.
    public var skippedDates: Set<CalendarDay>
    public let createdAt: Date
    public var updatedAt: Date
    /// Stored days that aren't `yyyy-MM-dd` (see `StoredDays`), kept as stored so writing the rule back
    /// doesn't change them. Any makes the rule unsupported.
    public let unreadableDays: [DayField: String]
    /// Skipped days read from the document that aren't `yyyy-MM-dd`. They are dropped (a skipped day
    /// only stops generation, and writing the rule back leaves them out) and kept here only so the
    /// reader can log them. Empty for a rule not decoded from the document.
    public let droppedSkippedDays: [String]

    /// When the rule falls due; nil when it can't be scheduled (unsupported frequency, interval outside
    /// 1...`RecurrenceSchedule.maximumInterval`, an unreadable day).
    public var schedule: RecurrenceSchedule? {
        guard unreadableDays.isEmpty else { return nil }
        return RecurrenceSchedule(frequency: frequency, interval: interval, startDate: startDate, endDate: endDate)
    }

    /// False for a rule this version can't generate (a type or frequency from a newer app, an interval
    /// out of range, an unreadable day).
    public var isSupported: Bool {
        type.isSupported && schedule != nil
    }

    // MARK: - Constructors

    public init(
        id: String = UUID().uuidString,
        scope: Scope,
        type: RecurringRuleType,
        amount: Amount?,
        accountId: String?,
        categoryId: String,
        description: String,
        tags: [String] = [],
        createdBy: String? = nil,
        frequency: RecurrenceFrequency,
        interval: Int = 1,
        startDate: CalendarDay,
        endDate: CalendarDay? = nil,
        generateFrom: CalendarDay? = nil,
        addAutomatically: Bool = false,
        skippedDates: Set<CalendarDay> = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        unreadableDays: [DayField: String] = [:],
        droppedSkippedDays: [String] = []
    ) {
        self.id = id
        self.scope = scope
        self.type = type
        self.amount = amount
        self.accountId = accountId
        self.categoryId = categoryId
        self.description = description
        self.tags = tags
        self.createdBy = createdBy
        self.frequency = frequency
        self.interval = interval
        self.startDate = startDate
        self.endDate = endDate
        self.generateFrom = generateFrom ?? startDate
        self.addAutomatically = addAutomatically
        self.skippedDates = skippedDates
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.unreadableDays = unreadableDays
        self.droppedSkippedDays = droppedSkippedDays
    }

    // MARK: - Public Methods

    /// Checks what a rule must satisfy before it is saved. Rules read from storage aren't checked
    /// (one from a newer app must still load).
    /// - Throws: `RecurringRuleValidationError`, the first rule broken.
    public func validate() throws {
        guard type.isSupported else { throw RecurringRuleValidationError.unsupportedType }
        try validateSchedule()
        try validatePayment()
        let createAsScope: Scope = addAutomatically ? .shared : .private
        guard scope == createAsScope else { throw RecurringRuleValidationError.scopeDoesNotMatchCreateAs }
        guard !addAutomatically || accountId != nil else { throw RecurringRuleValidationError.automaticRequiresAccount }
        guard !addAutomatically || amount != nil else { throw RecurringRuleValidationError.automaticRequiresAmount }
    }

    /// True when the rule ended before `today`: no more occurrences, listed under Ended.
    public func isEnded(asOf today: CalendarDay) -> Bool {
        endDate.map { $0 < today } ?? false
    }

    /// The day field as stored: the kept string when it was unreadable, else `yyyy-MM-dd` (nil for no
    /// end date).
    public func storedValue(of field: DayField) -> String? {
        if let raw = unreadableDays[field] { return raw }
        switch field {
        case .startDate: return startDate.stringValue
        case .endDate: return endDate?.stringValue
        case .generateFrom: return generateFrom.stringValue
        }
    }

    /// The id of the transaction or draft this rule makes on `day` (`OccurrenceID`).
    public func occurrenceId(on day: CalendarDay) -> String {
        OccurrenceID.make(day: day, type: type, amount: amount, accountId: accountId, categoryId: categoryId)
    }
}

/// Why a recurring rule can't be saved.
public enum RecurringRuleValidationError: Error, Equatable, Sendable {
    /// Not an expense or an income.
    case unsupportedType
    case unsupportedFrequency
    case intervalBelowOne
    /// Above `RecurrenceSchedule.maximumInterval`.
    case intervalAboveMaximum
    /// A stored day isn't `yyyy-MM-dd` (`RecurringRule.unreadableDays`): such a rule can't be edited.
    case unreadableDay
    case endBeforeStart
    case nonPositiveAmount
    /// Every rule needs a category.
    case missingCategory
    /// An account id that is set must not be empty (nil is Any account).
    case emptyAccount
    /// An amount needs an account: the account's currency is the amount's.
    case amountRequiresAccount
    /// The scope doesn't follow Create as.
    ///
    /// An automatic rule must be shared (its transactions must be identical on every device), a draft rule
    /// private (drafts are personal, ADR 0037).
    case scopeDoesNotMatchCreateAs
    /// An automatic transaction can't ask for its account.
    case automaticRequiresAccount
    /// An automatic transaction can't ask for its amount.
    case automaticRequiresAmount
}

// MARK: - Codable

/// The document form. `scope` isn't stored (everything in the document is shared) and decodes as
/// `.shared`. Unknown `type` / `frequency` values are kept (see `RecurringRuleType`,
/// `RecurrenceFrequency`), and so are start, end and `generateFrom` days that aren't valid
/// `yyyy-MM-dd` strings (`unreadableDays`; the rule is then unsupported). Skipped days that aren't
/// valid are dropped, since a skipped day only stops generation; `droppedSkippedDays` lists them.
extension RecurringRule: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, type, amount, accountId, categoryId, description, tags, createdBy
        case frequency, interval, startDate, endDate, generateFrom, addAutomatically, skippedDates
        case createdAt, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        scope = .shared
        type = try container.decode(RecurringRuleType.self, forKey: .type)
        amount = try container.decodeIfPresent(Amount.self, forKey: .amount)
        // Every rule in the document is automatic, so it has an account and a category; one without
        // them doesn't decode (the reader logs and skips it).
        accountId = try container.decode(String.self, forKey: .accountId)
        categoryId = try container.decode(String.self, forKey: .categoryId)
        description = try container.decode(String.self, forKey: .description)
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        createdBy = try container.decodeIfPresent(String.self, forKey: .createdBy)
        frequency = try container.decode(RecurrenceFrequency.self, forKey: .frequency)
        interval = try container.decode(Int.self, forKey: .interval)
        addAutomatically = try container.decode(Bool.self, forKey: .addAutomatically)
        let skipped = try container.decodeIfPresent([String].self, forKey: .skippedDates) ?? []
        skippedDates = Set(skipped.compactMap(CalendarDay.init(string:)))
        droppedSkippedDays = skipped.filter { CalendarDay(string: $0) == nil }
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        let days = StoredDays(
            startDate: try container.decode(String.self, forKey: .startDate),
            endDate: try container.decodeIfPresent(String.self, forKey: .endDate),
            generateFrom: try container.decode(String.self, forKey: .generateFrom),
            createdAt: createdAt
        )
        startDate = days.startDate
        endDate = days.endDate
        generateFrom = days.generateFrom
        unreadableDays = days.unreadable
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(type, forKey: .type)
        try container.encodeIfPresent(amount, forKey: .amount)
        try container.encodeIfPresent(accountId, forKey: .accountId)
        try container.encode(categoryId, forKey: .categoryId)
        try container.encode(description, forKey: .description)
        try container.encode(tags, forKey: .tags)
        try container.encodeIfPresent(createdBy, forKey: .createdBy)
        try container.encode(frequency, forKey: .frequency)
        try container.encode(interval, forKey: .interval)
        try container.encodeIfPresent(storedValue(of: .startDate), forKey: .startDate)
        try container.encodeIfPresent(storedValue(of: .endDate), forKey: .endDate)
        try container.encodeIfPresent(storedValue(of: .generateFrom), forKey: .generateFrom)
        try container.encode(addAutomatically, forKey: .addAutomatically)
        try container.encode(skippedDates.sorted().map(\.stringValue), forKey: .skippedDates)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}

// MARK: - Private Methods

private extension RecurringRule {
    /// Frequency, interval and days.
    func validateSchedule() throws {
        guard frequency.isSupported else { throw RecurringRuleValidationError.unsupportedFrequency }
        guard interval >= 1 else { throw RecurringRuleValidationError.intervalBelowOne }
        guard interval <= RecurrenceSchedule.maximumInterval else { throw RecurringRuleValidationError.intervalAboveMaximum }
        guard unreadableDays.isEmpty else { throw RecurringRuleValidationError.unreadableDay }
        if let endDate, endDate < startDate { throw RecurringRuleValidationError.endBeforeStart }
    }

    /// Amount, account and category: a category always; an amount needs an account (its currency).
    func validatePayment() throws {
        if let amount, amount.rawValue <= 0 { throw RecurringRuleValidationError.nonPositiveAmount }
        guard !categoryId.isEmpty else { throw RecurringRuleValidationError.missingCategory }
        if let accountId, accountId.isEmpty { throw RecurringRuleValidationError.emptyAccount }
        guard accountId != nil || amount == nil else { throw RecurringRuleValidationError.amountRequiresAccount }
    }
}
