import CoreDomain
import XCTest

final class RecurringRuleTests: XCTestCase {
    // MARK: - Validation

    func test_validate_acceptsDraftAndAutomaticRules() throws {
        XCTAssertNoThrow(try makeRule(scope: .private, amount: nil).validate(), "a private draft rule may have Any amount")
        XCTAssertNoThrow(try makeRule(scope: .shared, amount: 10, addAutomatically: true).validate())
    }

    func test_validate_automaticRuleMustBeShared() throws {
        assertInvalid(try makeRule(scope: .private, amount: 10, addAutomatically: true), .scopeDoesNotMatchCreateAs)
    }

    func test_validate_draftRuleMustBePrivate() throws {
        assertInvalid(try makeRule(scope: .shared, amount: 10), .scopeDoesNotMatchCreateAs)
        assertInvalid(try makeRule(scope: .shared, amount: nil), .scopeDoesNotMatchCreateAs)
    }

    func test_validate_automaticNeedsAnAmount() throws {
        assertInvalid(try makeRule(scope: .shared, amount: nil, addAutomatically: true), .automaticRequiresAmount)
    }

    func test_validate_automaticNeedsAnAccount() throws {
        assertInvalid(try makeRule(amount: nil, accountId: nil, addAutomatically: true), .automaticRequiresAccount)
    }

    func test_validate_draftRule_anyAccountAndAnyAmount_isValid() throws {
        XCTAssertNoThrow(try makeRule(amount: nil, accountId: nil).validate())
        XCTAssertNoThrow(try makeRule(amount: nil, accountId: "acc-1").validate(), "an account without an amount")
    }

    func test_validate_amountNeedsAnAccount() throws {
        assertInvalid(try makeRule(amount: 10, accountId: nil), .amountRequiresAccount)
    }

    func test_validate_categoryIsRequired() throws {
        assertInvalid(try makeRule(categoryId: ""), .missingCategory)
        assertInvalid(try makeRule(categoryId: "", addAutomatically: true), .missingCategory)
    }

    func test_validate_emptyAccountId_isInvalid() throws {
        assertInvalid(try makeRule(amount: nil, accountId: ""), .emptyAccount)
    }

    func test_validate_rejectsBrokenSchedulesTypesAndAmounts() throws {
        var rule = try makeRule()
        rule.interval = 0
        assertInvalid(rule, .intervalBelowOne)

        rule = try makeRule()
        rule.endDate = rule.startDate.adding(days: -1)
        assertInvalid(rule, .endBeforeStart)

        rule = try makeRule()
        rule.type = RecurringRuleType(storedValue: "transfer")
        assertInvalid(rule, .unsupportedType)

        rule = try makeRule()
        rule.frequency = RecurrenceFrequency(storedValue: "hourly")
        assertInvalid(rule, .unsupportedFrequency)

        assertInvalid(try makeRule(amount: 0), .nonPositiveAmount)
    }

    func test_ruleTypes_haveNoTransfers() {
        XCTAssertNil(RecurringRuleType(transactionType: .transfer))
        XCTAssertEqual(RecurringRuleType(transactionType: .income), .income)
    }

    func test_isEnded_afterTheEndDayOnly() throws {
        var rule = try makeRule()
        let end = try XCTUnwrap(CalendarDay(string: "2026-03-31"))
        rule.endDate = end

        XCTAssertFalse(rule.isEnded(asOf: end))
        XCTAssertTrue(rule.isEnded(asOf: end.adding(days: 1)))
        rule.endDate = nil
        XCTAssertFalse(rule.isEnded(asOf: end.adding(days: 1_000)))
    }

    // MARK: - Codable (document form)

    func test_codable_roundTrips_withoutScope() throws {
        var rule = try makeRule(amount: 12.5, addAutomatically: true)
        rule.tags = ["home", "bills"]
        rule.endDate = try XCTUnwrap(CalendarDay(string: "2027-01-01"))
        rule.skippedDates = [try XCTUnwrap(CalendarDay(string: "2026-02-01"))]
        rule.createdBy = "Anna"

        let data = try JSONEncoder().encode(rule)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        XCTAssertNil(json["scope"], "everything in the document is shared")
        XCTAssertEqual(json["startDate"] as? String, "2026-01-31")
        XCTAssertEqual(json["skippedDates"] as? [String], ["2026-02-01"])
        XCTAssertEqual(json["amount"] as? Int, 125_000)
        XCTAssertEqual(try JSONDecoder().decode(RecurringRule.self, from: data), rule)
    }

    func test_decode_privateRuleComesBackShared() throws {
        let rule = try makeRule(scope: .private)

        let decoded = try JSONDecoder().decode(RecurringRule.self, from: JSONEncoder().encode(rule))

        XCTAssertEqual(decoded.scope, .shared)
    }

    func test_decode_unknownTypeAndFrequency_loadsAsUnsupportedAndRoundTrips() throws {
        var json = try encodedJSON(try makeRule(addAutomatically: true))
        json["type"] = "transfer"
        json["frequency"] = "fortnightly"

        let decoded = try JSONDecoder().decode(RecurringRule.self, from: JSONSerialization.data(withJSONObject: json))

        XCTAssertEqual(decoded.type, RecurringRuleType(storedValue: "transfer"))
        XCTAssertEqual(decoded.frequency, RecurrenceFrequency(storedValue: "fortnightly"))
        XCTAssertFalse(decoded.isSupported)
        XCTAssertNil(decoded.schedule)
        let reencoded = try encodedJSON(decoded)
        XCTAssertEqual(reencoded["type"] as? String, "transfer")
        XCTAssertEqual(reencoded["frequency"] as? String, "fortnightly")
    }

    func test_decode_badSkippedDay_isIgnored() throws {
        var json = try encodedJSON(try makeRule(addAutomatically: true))
        json["skippedDates"] = ["2026-02-01", "someday"]

        let decoded = try JSONDecoder().decode(RecurringRule.self, from: JSONSerialization.data(withJSONObject: json))

        XCTAssertEqual(decoded.skippedDates.map(\.stringValue), ["2026-02-01"])
        XCTAssertEqual(decoded.droppedSkippedDays, ["someday"], "kept for the reader's log")
        XCTAssertTrue(decoded.isSupported)
        XCTAssertEqual(try encodedJSON(decoded)["skippedDates"] as? [String], ["2026-02-01"])
    }

    func test_storedValue_ofAKnownFrequencyOrType_isNeverUnsupported() {
        for frequency in RecurrenceFrequency.supported {
            XCTAssertEqual(RecurrenceFrequency(storedValue: frequency.storedValue), frequency)
        }
        XCTAssertEqual(RecurrenceFrequency(storedValue: "daily"), .daily)
        XCTAssertEqual(RecurringRuleType(storedValue: "expense"), .expense)
        XCTAssertEqual(RecurringRuleType(storedValue: "income"), .income)
        XCTAssertTrue(RecurrenceFrequency(storedValue: "daily").isSupported)
    }

    func test_storedValue_unknown_isUnsupported_andKeepsTheString() {
        let frequency = RecurrenceFrequency(storedValue: "hourly")
        let type = RecurringRuleType(storedValue: "transfer")

        XCTAssertFalse(frequency.isSupported)
        XCTAssertFalse(type.isSupported)
        XCTAssertEqual(frequency.storedValue, "hourly")
        XCTAssertEqual(type.storedValue, "transfer")
        if case .unsupported(let value) = frequency {
            XCTAssertEqual(value.storedValue, "hourly")
        } else {
            XCTFail("expected unsupported")
        }
    }

    func test_decode_unreadableDays_loadAsUnsupported_andRoundTripUnchanged() throws {
        var json = try encodedJSON(try makeRule(addAutomatically: true))
        json["startDate"] = "31/01/2026"
        json["endDate"] = "2026-02-30"
        json["generateFrom"] = "soon"

        let decoded = try JSONDecoder().decode(RecurringRule.self, from: JSONSerialization.data(withJSONObject: json))

        XCTAssertFalse(decoded.isSupported)
        XCTAssertNil(decoded.schedule)
        XCTAssertNil(decoded.endDate)
        XCTAssertEqual(decoded.unreadableDays, [.startDate: "31/01/2026", .endDate: "2026-02-30", .generateFrom: "soon"])
        let reencoded = try encodedJSON(decoded)
        XCTAssertEqual(reencoded["startDate"] as? String, "31/01/2026")
        XCTAssertEqual(reencoded["endDate"] as? String, "2026-02-30")
        XCTAssertEqual(reencoded["generateFrom"] as? String, "soon")
        assertInvalid(decoded, .unreadableDay)
    }

    func test_decode_oneUnreadableDay_keepsTheReadableOnes() throws {
        var json = try encodedJSON(try makeRule(addAutomatically: true))
        json["endDate"] = "never"

        let decoded = try JSONDecoder().decode(RecurringRule.self, from: JSONSerialization.data(withJSONObject: json))

        XCTAssertEqual(decoded.startDate.stringValue, "2026-01-31")
        XCTAssertEqual(decoded.unreadableDays, [.endDate: "never"])
        XCTAssertEqual(decoded.storedValue(of: .endDate), "never")
        XCTAssertEqual(decoded.storedValue(of: .startDate), "2026-01-31")
        XCTAssertFalse(decoded.isSupported)
    }

    func test_storedDays_standInIsTheCreationDayInUTC() {
        let days = RecurringRule.StoredDays(
            startDate: "x",
            endDate: nil,
            generateFrom: "2026-03-01",
            createdAt: Date(timeIntervalSince1970: 1_768_557_600)
        )

        XCTAssertEqual(days.startDate.stringValue, "2026-01-16")
        XCTAssertEqual(days.generateFrom.stringValue, "2026-03-01")
        XCTAssertNil(days.endDate)
        XCTAssertEqual(days.unreadable, [.startDate: "x"])
    }

    func test_intervalAboveTheMaximum_isUnsupported_andInvalid() throws {
        for interval in [1_000, Int.max] {
            var json = try encodedJSON(try makeRule(addAutomatically: true))
            json["interval"] = interval

            let decoded = try JSONDecoder().decode(RecurringRule.self, from: JSONSerialization.data(withJSONObject: json))

            XCTAssertFalse(decoded.isSupported)
            XCTAssertNil(decoded.schedule)
            XCTAssertEqual(try encodedJSON(decoded)["interval"] as? Int, interval)
            assertInvalid(decoded, .intervalAboveMaximum)
        }
        var rule = try makeRule()
        rule.interval = 999
        XCTAssertTrue(rule.isSupported)
        XCTAssertNoThrow(try rule.validate())
    }

    func test_decode_missingOptionalFields() throws {
        var json = try encodedJSON(try makeRule(amount: nil))
        json["tags"] = nil
        json["skippedDates"] = nil

        let decoded = try JSONDecoder().decode(RecurringRule.self, from: JSONSerialization.data(withJSONObject: json))

        XCTAssertNil(decoded.amount)
        XCTAssertEqual(decoded.tags, [])
        XCTAssertEqual(decoded.skippedDates, [])
    }

    /// Every rule in the document is automatic: one without an account or a category doesn't load.
    func test_decode_missingAccountOrCategory_fails() throws {
        for key in ["accountId", "categoryId"] {
            var json = try encodedJSON(try makeRule(addAutomatically: true))
            json[key] = nil

            XCTAssertThrowsError(
                try JSONDecoder().decode(RecurringRule.self, from: JSONSerialization.data(withJSONObject: json)),
                key
            )
        }
    }

    func test_generateFrom_defaultsToTheStart() throws {
        let rule = try makeRule()

        XCTAssertEqual(rule.generateFrom, rule.startDate)
    }
}

// MARK: - Private Methods

private extension RecurringRuleTests {
    /// A draft rule by default. `scope` defaults to the one Create as gives (`addAutomatically`).
    func makeRule(
        scope: RecurringRule.Scope? = nil,
        amount: Amount? = 900,
        accountId: String? = "acc-1",
        categoryId: String = "cat-1",
        addAutomatically: Bool = false
    ) throws -> RecurringRule {
        RecurringRule(
            id: "rule-1",
            scope: scope ?? (addAutomatically ? RecurringRule.Scope.shared : .private),
            type: .expense,
            amount: amount,
            accountId: accountId,
            categoryId: categoryId,
            description: "Rent",
            frequency: .monthly,
            startDate: try XCTUnwrap(CalendarDay(string: "2026-01-31")),
            addAutomatically: addAutomatically,
            createdAt: Date(timeIntervalSince1970: 1_790_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_790_000_100)
        )
    }

    func encodedJSON(_ rule: RecurringRule) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: JSONEncoder().encode(rule)) as? [String: Any])
    }

    func assertInvalid(
        _ rule: @autoclosure () throws -> RecurringRule,
        _ expected: RecurringRuleValidationError,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(try rule().validate(), file: file, line: line) { error in
            XCTAssertEqual(error as? RecurringRuleValidationError, expected, file: file, line: line)
        }
    }
}

/// Reminder times stay within a day.
final class RecurringReminderTests: XCTestCase {
    func test_timeOutsideADay_isClampedAtInit() {
        XCTAssertEqual(RecurringReminder(ruleId: "r", isEnabled: true, timeOfDayMinutes: -5).timeOfDayMinutes, 0)
        XCTAssertEqual(RecurringReminder(ruleId: "r", isEnabled: true, timeOfDayMinutes: 1_440).timeOfDayMinutes, 1_439)
        XCTAssertEqual(RecurringReminder(ruleId: "r", isEnabled: true, timeOfDayMinutes: 600).timeOfDayMinutes, 600)
    }

    func test_timeOutsideADay_isClampedWhenSet() {
        var reminder = RecurringReminder(ruleId: "r", isEnabled: true)

        reminder.timeOfDayMinutes = 5_000
        XCTAssertEqual(reminder.timeOfDayMinutes, 1_439)
        reminder.timeOfDayMinutes = -1
        XCTAssertEqual(reminder.timeOfDayMinutes, 0)
        XCTAssertEqual(RecurringReminder.validTimeOfDayMinutes, 0...1_439)
    }
}
