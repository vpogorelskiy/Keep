import CoreDomain
import XCTest

final class OccurrenceIDTests: XCTestCase {
    // MARK: - Format

    /// Vectors computed with Python's `uuid.uuid5` (RFC 4122), so other platforms can check theirs.
    func test_matchesRFC4122Vectors() throws {
        let day = try XCTUnwrap(CalendarDay(string: "2026-11-16"))

        XCTAssertEqual(
            OccurrenceID.make(day: day, type: .expense, amount: Amount(rawValue: 9_000_000), accountId: "acc-1", categoryId: "cat-1"),
            "9EA5472C-D556-58AD-98D4-C2265E0AC583"
        )
        XCTAssertEqual(
            OccurrenceID.make(day: day, type: .income, amount: nil, accountId: "acc-1", categoryId: "cat-1"),
            "77E0825B-CA75-5CE8-A2E6-C70880B9595C"
        )
        XCTAssertEqual(
            OccurrenceID.make(day: day, type: .expense, amount: nil, accountId: "acc-1", categoryId: "cat-1"),
            "CA3E0658-922F-5A22-ADF3-9B872D549937"
        )
    }

    /// The contract's vector for an Any-account draft rule (so Any amount too): the account hashes as
    /// the empty string.
    func test_anyAccount_hashesAsEmpty() throws {
        var rule = try makeRule()
        rule.accountId = nil
        rule.amount = nil
        let day = try XCTUnwrap(CalendarDay(string: "2026-11-16"))

        XCTAssertEqual(rule.occurrenceId(on: day), "8C789703-93B6-50FD-9D2A-7820CC7A7714")
        XCTAssertEqual(
            OccurrenceID.make(day: day, type: .expense, amount: nil, accountId: nil, categoryId: "cat-1"),
            "8C789703-93B6-50FD-9D2A-7820CC7A7714"
        )
    }

    func test_name_format() throws {
        let day = try XCTUnwrap(CalendarDay(string: "2026-01-05"))

        XCTAssertEqual(
            OccurrenceID.name(day: day, type: .expense, amount: Amount(rawValue: 125_000), accountId: "a", categoryId: "c"),
            "2026-01-05|expense|125000|a|c"
        )
        XCTAssertEqual(OccurrenceID.name(day: day, type: .income, amount: nil, accountId: "a", categoryId: "c"), "2026-01-05|income||a|c")
        XCTAssertEqual(OccurrenceID.name(day: day, type: .income, amount: nil, accountId: nil, categoryId: "c"), "2026-01-05|income|||c")
    }

    func test_isAVersion5UUIDInUppercase() throws {
        let id = OccurrenceID.make(day: try XCTUnwrap(CalendarDay(string: "2026-01-05")), type: .expense, amount: nil, accountId: "a", categoryId: "c")
        let uuid = try XCTUnwrap(UUID(uuidString: id))

        XCTAssertEqual(uuid.uuidString, id)
        XCTAssertEqual(uuid.uuid.6 >> 4, 5, "version")
        XCTAssertEqual(uuid.uuid.8 >> 6, 0b10, "RFC 4122 variant")
    }

    // MARK: - Determinism

    func test_ruleId_nameTagsAndCreateAs_dontChangeTheId() throws {
        let first = try makeRule(id: "rule-a", description: "Rent", tags: ["home"], addAutomatically: true)
        let second = try makeRule(id: "rule-b", description: "Flat", tags: [])
        let day = try XCTUnwrap(CalendarDay(string: "2026-02-01"))

        XCTAssertEqual(first.occurrenceId(on: day), second.occurrenceId(on: day))
        XCTAssertEqual(first.occurrenceId(on: day), first.occurrenceId(on: day))
    }

    func test_paymentSettingsAndDay_changeTheId() throws {
        let rule = try makeRule()
        let day = try XCTUnwrap(CalendarDay(string: "2026-02-01"))
        let changes: [(inout RecurringRule) -> Void] = [
            { $0.amount = 1 }, { $0.amount = nil }, { $0.type = .income },
            { $0.accountId = "other" }, { $0.categoryId = "other" }, { $0.accountId = nil; $0.amount = nil }
        ]
        var variants: [RecurringRule] = []
        for change in changes {
            var variant = rule
            change(&variant)
            variants.append(variant)
        }

        let ids = Set([rule.occurrenceId(on: day), rule.occurrenceId(on: day.adding(days: 1))] + variants.map { $0.occurrenceId(on: day) })

        XCTAssertEqual(ids.count, variants.count + 2)
    }
}

// MARK: - Private Methods

private extension OccurrenceIDTests {
    func makeRule(
        id: String = "rule",
        description: String = "Rent",
        tags: [String] = [],
        addAutomatically: Bool = false
    ) throws -> RecurringRule {
        RecurringRule(
            id: id,
            scope: addAutomatically ? .shared : .private,
            type: .expense,
            amount: Amount(rawValue: 9_000_000),
            accountId: "acc-1",
            categoryId: "cat-1",
            description: description,
            tags: tags,
            frequency: .monthly,
            startDate: try XCTUnwrap(CalendarDay(string: "2026-01-01")),
            addAutomatically: addAutomatically
        )
    }
}
