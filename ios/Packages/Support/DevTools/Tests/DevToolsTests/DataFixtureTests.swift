import CoreDomain
import XCTest
@testable import DevTools

final class DataFixtureTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 2026-03-10 10:00 UTC
    private let now = Date(timeIntervalSince1970: 1_773_136_800)

    func testDemoFixtureIsBundledAndConsistent() throws {
        XCTAssertTrue(FixtureLoader.availableFixtureNames().contains("demo"))

        let fixture = try FixtureLoader.fixture(named: "demo")
        let resolved = try fixture.resolve(now: now, calendar: calendar)

        XCTAssertFalse(resolved.accounts.isEmpty)
        XCTAssertFalse(resolved.transactions.isEmpty)
        let categoryIds = Set(resolved.categories.map(\.id))
        for category in resolved.categories {
            if let parent = category.parentCategoryId {
                XCTAssertTrue(categoryIds.contains(parent), "\(category.id) has unknown parent \(parent)")
            }
        }
        for transaction in resolved.transactions {
            if let categoryId = transaction.categoryId {
                XCTAssertTrue(categoryIds.contains(categoryId), "\(transaction.id) has unknown category")
            }
            XCTAssertLessThanOrEqual(transaction.date, now)
        }
        let tagged = resolved.transactions.filter { !$0.tags.isEmpty }.count
        XCTAssertGreaterThan(tagged, 0)
        XCTAssertLessThan(tagged, resolved.transactions.count)
        XCTAssertEqual(Set(resolved.tags).count, resolved.tags.count)

        let splits = Dictionary(grouping: resolved.transactions.filter { $0.groupId != nil }) { $0.groupId ?? "" }
        XCTAssertGreaterThanOrEqual(splits.count, 2, "demo should include splits")
        for parts in splits.values {
            XCTAssertGreaterThanOrEqual(parts.count, 2)
        }
    }

    func testEveryBundledFixtureResolves() throws {
        let names = FixtureLoader.availableFixtureNames()
        XCTAssertTrue(names.contains("recurring"))
        for name in names {
            XCTAssertNoThrow(try FixtureLoader.fixture(named: name).resolve(now: now, calendar: calendar), name)
        }
    }

    func testResolvesSplitsLikeTheGroupForm() throws {
        let fixture = try decode("""
        {
          "accounts": [{ "id": "a", "name": "A", "type": "cash", "currencyCode": "USD" }],
          "transactions": [
            { "id": "s", "type": "income", "accountId": "a", "description": "Pay", "tags": ["Work"], "daysAgo": 1, "time": "10:00",
              "parts": [
                { "id": "s1", "amount": "100", "categoryId": "salary" },
                { "id": "s2", "amount": "25.50", "categoryId": "bonus" }
              ] }
          ]
        }
        """)

        let transactions = try fixture.resolve(now: now, calendar: calendar).transactions

        XCTAssertEqual(transactions.map(\.id), ["s1", "s2"], "no record for the split itself")
        for part in transactions {
            XCTAssertEqual(part.groupId, "s")
            XCTAssertEqual(part.type, .income)
            XCTAssertEqual(part.toAccountId, "a")
            XCTAssertEqual(part.fromAccountId, "")
            XCTAssertEqual(part.fromAmount, .zero)
            XCTAssertEqual(part.date, transactions[0].date)
            XCTAssertEqual(part.tags, ["work"], "every part carries the split's tags")
            XCTAssertEqual(part.description, "Pay", "every part carries the split's description")
        }
        XCTAssertEqual(transactions[0].categoryId, "salary")
        XCTAssertEqual(transactions[1].categoryId, "bonus")
        XCTAssertEqual(transactions[1].toAmount, Amount(string: "25.50"))
    }

    func testRejectsInvalidSplits() throws {
        func resolveTransaction(_ json: String) throws {
            let fixture = try decode("""
            { "accounts": [{ "id": "a", "name": "A", "type": "cash", "currencyCode": "USD" },
                           { "id": "b", "name": "B", "type": "cash", "currencyCode": "USD" }],
              "transactions": [\(json)] }
            """)
            _ = try fixture.resolve(now: now, calendar: calendar)
        }
        let twoParts = #"[{ "id": "p1", "amount": "1" }, { "id": "p2", "amount": "2" }]"#

        XCTAssertThrowsError(try resolveTransaction(
            #"{ "id": "t", "type": "transfer", "accountId": "a", "toAccountId": "b", "daysAgo": 0, "parts": \#(twoParts) }"#
        )) { XCTAssertEqual($0 as? FixtureError, .invalidSplit(entityId: "t", reason: "only incomes and expenses can be split")) }

        XCTAssertThrowsError(try resolveTransaction(
            #"{ "id": "t", "type": "expense", "accountId": "a", "daysAgo": 0, "parts": [{ "id": "p1", "amount": "1" }] }"#
        )) { XCTAssertEqual($0 as? FixtureError, .invalidSplit(entityId: "t", reason: "needs at least 2 parts")) }

        XCTAssertThrowsError(try resolveTransaction(
            #"{ "id": "t", "type": "expense", "amount": "10", "accountId": "a", "daysAgo": 0, "parts": \#(twoParts) }"#
        )) { XCTAssertEqual($0 as? FixtureError, .invalidSplit(entityId: "t", reason: "amount 10 isn't the sum of its parts")) }

        XCTAssertNoThrow(try resolveTransaction(
            #"{ "id": "t", "type": "expense", "amount": "3", "accountId": "a", "daysAgo": 0, "parts": \#(twoParts) }"#
        ))

        XCTAssertThrowsError(try resolveTransaction(
            #"{ "id": "t", "type": "expense", "accountId": "a", "daysAgo": 0 }"#
        )) { XCTAssertEqual($0 as? FixtureError, .missingAmount(entityId: "t")) }
    }

    func testUnknownFixtureThrowsNotFound() {
        XCTAssertThrowsError(try FixtureLoader.fixture(named: "nope")) { error in
            XCTAssertEqual(error as? FixtureError, .fixtureNotFound("nope"))
        }
        XCTAssertThrowsError(try FixtureLoader.fixture(named: "../demo"))
        XCTAssertThrowsError(try FixtureLoader.fixture(named: "/nowhere/x.fixture.json")) { error in
            XCTAssertEqual(error as? FixtureError, .fixtureNotFound("/nowhere/x.fixture.json"))
        }
    }

    func testLoadsAFixtureFromAnAbsolutePath() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("store-de.fixture.json")
        try Data("""
        { "accounts": [{ "id": "a", "name": "Karte", "type": "cash", "currencyCode": "EUR" }] }
        """.utf8).write(to: file)

        let fixture = try FixtureLoader.fixture(named: file.path)

        XCTAssertEqual(fixture.accounts.map(\.name), ["Karte"])
    }

    func testResolvesDatesRelativeToNowAndClampsFutureTimes() throws {
        let fixture = try decode("""
        {
          "accounts": [{ "id": "a", "name": "A", "type": "cash", "currencyCode": "USD" }],
          "transactions": [
            { "id": "t1", "type": "expense", "amount": "5", "accountId": "a", "daysAgo": 2, "time": "08:15" },
            { "id": "t2", "type": "expense", "amount": "5", "accountId": "a", "daysAgo": 0, "time": "23:00" },
            { "id": "t3", "type": "expense", "amount": "5", "accountId": "a", "daysAgo": 1 }
          ]
        }
        """)

        let transactions = try fixture.resolve(now: now, calendar: calendar).transactions

        XCTAssertEqual(transactions[0].date, date("2026-03-08T08:15:00Z"))
        XCTAssertEqual(transactions[1].date, now)
        XCTAssertEqual(transactions[2].date, date("2026-03-09T12:00:00Z"))
    }

    func testMonthsAgoMovesTheDateIntoAnEarlierMonth() throws {
        let fixture = try decode("""
        {
          "accounts": [{ "id": "a", "name": "A", "type": "cash", "currencyCode": "USD" }],
          "transactions": [
            { "id": "t1", "type": "expense", "amount": "5", "accountId": "a", "monthsAgo": 1, "daysAgo": 0, "time": "08:00" },
            { "id": "t2", "type": "expense", "amount": "5", "accountId": "a", "monthsAgo": 1, "daysAgo": 3, "time": "08:00" }
          ]
        }
        """)

        let transactions = try fixture.resolve(now: now, calendar: calendar).transactions

        XCTAssertEqual(transactions[0].date, date("2026-02-10T08:00:00Z"))
        XCTAssertEqual(transactions[1].date, date("2026-02-07T08:00:00Z"))
    }

    func testMonthsAgoAtMonthEndClampsToTheShorterMonth() throws {
        let fixture = try decode("""
        {
          "accounts": [{ "id": "a", "name": "A", "type": "cash", "currencyCode": "USD" }],
          "transactions": [{ "id": "t", "type": "expense", "amount": "5", "accountId": "a", "monthsAgo": 1, "daysAgo": 0, "time": "08:00" }]
        }
        """)
        let endOfMarch = date("2026-03-31T10:00:00Z")

        let transactions = try fixture.resolve(now: endOfMarch, calendar: calendar).transactions

        XCTAssertEqual(transactions.first?.date, date("2026-02-28T08:00:00Z"))
    }

    func testRejectsNegativeDateOffsets() throws {
        let fixture = try decode("""
        {
          "accounts": [{ "id": "a", "name": "A", "type": "cash", "currencyCode": "USD" }],
          "transactions": [{ "id": "t", "type": "expense", "amount": "5", "accountId": "a", "monthsAgo": -1, "daysAgo": 0 }]
        }
        """)
        XCTAssertThrowsError(try fixture.resolve(now: now, calendar: calendar)) { error in
            XCTAssertEqual(error as? FixtureError, .invalidDateOffset(entityId: "t"))
        }
    }

    func testBudgetFixtureIsBundledAndConsistent() throws {
        let fixture = try FixtureLoader.fixture(named: "budget")
        let resolved = try fixture.resolve(now: now, calendar: calendar)

        let categoryIds = Set(resolved.categories.map(\.id))
        for line in fixture.budgetLines {
            if let categoryId = line.categoryId {
                XCTAssertTrue(categoryIds.contains(categoryId), "a budget line refers to unknown category \(categoryId)")
            }
        }
        for transaction in resolved.transactions {
            XCTAssertTrue(transaction.categoryId.map(categoryIds.contains) ?? true, "\(transaction.id) has unknown category")
        }
        let months = Set(resolved.transactions.map { calendar.component(.month, from: $0.date) })
        XCTAssertEqual(months, [2, 3], "the current month and the previous one (the Past Month screenshot)")
    }

    func testAppStoreDraftsFixtureOnlyAddsDraftsToTheStoreFixture() throws {
        let store = try FixtureLoader.fixture(named: "appstore")
        var drafts = try FixtureLoader.fixture(named: "appstore-drafts")

        XCTAssertFalse(drafts.drafts.isEmpty)
        drafts.drafts = []
        drafts.merchantCategories = []
        XCTAssertEqual(drafts, store, "the store screenshots must show the same figures")
    }

    func testMapsTransactionTypesToAccountSides() throws {
        let fixture = try decode("""
        {
          "accounts": [
            { "id": "a", "name": "A", "type": "cash", "currencyCode": "USD", "initialBalance": "10.50" },
            { "id": "b", "name": "B", "type": "bankAccount", "currencyCode": "EUR" }
          ],
          "transactions": [
            { "id": "e", "type": "expense", "amount": "1.25", "accountId": "a", "categoryId": "food", "daysAgo": 0, "time": "01:00", "tags": [" Work ", "work", ""] },
            { "id": "i", "type": "income", "amount": "100", "accountId": "b", "daysAgo": 0, "time": "01:00" },
            { "id": "t", "type": "transfer", "amount": "50", "toAmount": "46", "accountId": "a", "toAccountId": "b", "categoryId": "food", "daysAgo": 0, "time": "01:00" }
          ]
        }
        """)

        let resolved = try fixture.resolve(now: now, calendar: calendar)
        let byId = Dictionary(uniqueKeysWithValues: resolved.transactions.map { ($0.id, $0) })

        XCTAssertEqual(resolved.accounts[0].initialBalance, Amount(string: "10.50"))
        XCTAssertEqual(byId["e"]?.fromAccountId, "a")
        XCTAssertEqual(byId["e"]?.fromAmount, Amount(string: "1.25"))
        XCTAssertEqual(byId["e"]?.toAmount, .zero)
        XCTAssertEqual(byId["e"]?.tags, ["work"])
        XCTAssertEqual(byId["i"]?.toAccountId, "b")
        XCTAssertEqual(byId["i"]?.toAmount, Amount(string: "100"))
        XCTAssertEqual(byId["i"]?.fromAccountId, "")
        XCTAssertEqual(byId["t"]?.fromAmount, Amount(string: "50"))
        XCTAssertEqual(byId["t"]?.toAmount, Amount(string: "46"))
        XCTAssertNil(byId["t"]?.categoryId)
        XCTAssertEqual(resolved.tags, ["work"])
    }

    func testRejectsUnknownAccountAndBadAmount() throws {
        let unknownAccount = try decode("""
        { "transactions": [{ "id": "t", "type": "expense", "amount": "5", "accountId": "x", "daysAgo": 0 }] }
        """)
        XCTAssertThrowsError(try unknownAccount.resolve(now: now, calendar: calendar)) { error in
            XCTAssertEqual(error as? FixtureError, .unknownAccount(entityId: "t", accountId: "x"))
        }
        // An account already in the store is a valid reference.
        XCTAssertNoThrow(try unknownAccount.resolve(now: now, calendar: calendar, existingAccountIds: ["x"]))

        let badAmount = try decode("""
        {
          "accounts": [{ "id": "a", "name": "A", "type": "cash", "currencyCode": "USD" }],
          "transactions": [{ "id": "t", "type": "expense", "amount": "abc", "accountId": "a", "daysAgo": 0 }]
        }
        """)
        XCTAssertThrowsError(try badAmount.resolve(now: now, calendar: calendar)) { error in
            XCTAssertEqual(error as? FixtureError, .invalidAmount(entityId: "t", value: "abc"))
        }
    }

    func testResolvesRecurringRulesRelativeToTheLoadDay() throws {
        let fixture = try decode("""
        {
          "accounts": [{ "id": "a", "name": "A", "type": "cash", "currencyCode": "USD" }],
          "recurringRules": [
            { "id": "rent", "shared": true, "type": "expense", "amount": "900", "accountId": "a", "categoryId": "housing",
              "description": "Rent", "tags": ["Home"], "frequency": "monthly", "startDaysAgo": 40, "endDaysAgo": -300,
              "addAutomatically": true, "time": "08:30" },
            { "id": "gym", "type": "expense", "accountId": "a", "categoryId": "fitness", "frequency": "weekly",
              "interval": 2, "startDaysAgo": 3, "generateFromDaysAgo": 1 },
            { "id": "groceries", "type": "expense", "categoryId": "food", "frequency": "weekly", "startDaysAgo": 0 }
          ]
        }
        """)
        let resolved = try fixture.resolve(now: now, calendar: calendar)
        let byId = Dictionary(uniqueKeysWithValues: resolved.recurringRules.map { ($0.id, $0) })
        let today = CalendarDay(now, in: calendar)

        let rent = try XCTUnwrap(byId["rent"])
        XCTAssertEqual(rent.scope, .shared)
        XCTAssertEqual(rent.amount, Amount(string: "900"))
        XCTAssertEqual(rent.startDate, today.adding(days: -40))
        XCTAssertEqual(rent.endDate, today.adding(days: 300))
        // Nothing before tomorrow is generated unless asked for.
        XCTAssertEqual(rent.generateFrom, today.adding(days: 1))
        XCTAssertTrue(rent.addAutomatically)
        XCTAssertEqual(rent.tags, ["home"])
        XCTAssertEqual(rent.createdAt, date("2026-03-10T08:30:00Z"))

        let gym = try XCTUnwrap(byId["gym"])
        XCTAssertEqual(gym.scope, .private)
        XCTAssertNil(gym.amount, "No amount is Any amount")
        XCTAssertEqual(gym.interval, 2)
        XCTAssertEqual(gym.description, "")
        XCTAssertEqual(gym.generateFrom, today.adding(days: -1))
        XCTAssertEqual(resolved.tags, ["home"])

        let groceries = try XCTUnwrap(byId["groceries"])
        XCTAssertNil(groceries.accountId, "No account is Any account")
        XCTAssertNil(groceries.amount)
        XCTAssertEqual(groceries.categoryId, "food")
    }

    func testRejectsInvalidRecurringRules() throws {
        let automaticPrivate = try decode("""
        {
          "accounts": [{ "id": "a", "name": "A", "type": "cash", "currencyCode": "USD" }],
          "recurringRules": [{ "id": "r", "type": "expense", "amount": "5", "accountId": "a", "categoryId": "c",
                               "frequency": "daily", "startDaysAgo": 0, "addAutomatically": true }]
        }
        """)
        let amountWithoutAccount = try decode("""
        { "recurringRules": [{ "id": "r", "type": "expense", "amount": "5", "categoryId": "c", "frequency": "daily",
                               "startDaysAgo": 0 }] }
        """)
        XCTAssertThrowsError(try automaticPrivate.resolve(now: now, calendar: calendar)) { error in
            guard case .invalidRecurringRule(let entityId, _) = error as? FixtureError else {
                return XCTFail("Unexpected error \(error)")
            }
            XCTAssertEqual(entityId, "r")
        }
        XCTAssertThrowsError(try amountWithoutAccount.resolve(now: now, calendar: calendar)) { error in
            XCTAssertEqual(error as? FixtureError, .invalidRecurringRule(entityId: "r", reason: "amountRequiresAccount"))
        }

        let unknownAccount = try decode("""
        { "recurringRules": [{ "id": "r", "type": "income", "accountId": "x", "categoryId": "c", "frequency": "yearly",
                               "startDaysAgo": 0 }] }
        """)
        XCTAssertThrowsError(try unknownAccount.resolve(now: now, calendar: calendar)) { error in
            XCTAssertEqual(error as? FixtureError, .unknownAccount(entityId: "r", accountId: "x"))
        }
    }

    func testResolvesSiriDrafts() throws {
        let fixture = try decode("""
        {
          "accounts": [{ "id": "a", "name": "A", "type": "cash", "currencyCode": "USD" }],
          "drafts": [
            { "id": "d1", "type": "expense", "amount": "4.50", "accountId": "a", "categoryId": "food",
              "spokenText": "Coffee four fifty", "daysAgo": 0, "time": "09:00" },
            { "id": "d2", "type": "expense", "spokenText": "Taxi twenty", "isInterpreting": true, "daysAgo": 0 }
          ]
        }
        """)
        let resolved = try fixture.resolve(now: now, calendar: calendar)
        let byId = Dictionary(uniqueKeysWithValues: resolved.drafts.map { ($0.id, $0) })

        let filled = try XCTUnwrap(byId["d1"])
        XCTAssertEqual(filled.transaction.fromAmount, Amount(string: "4.50"))
        XCTAssertEqual(filled.transaction.fromAccountId, "a")
        XCTAssertEqual(filled.spokenText, "Coffee four fifty")
        XCTAssertFalse(filled.needsInterpretation)
        XCTAssertNil(filled.recurrence)
        XCTAssertTrue(filled.transaction.isDraft)

        let interpreting = try XCTUnwrap(byId["d2"])
        XCTAssertTrue(interpreting.needsInterpretation)
        XCTAssertEqual(interpreting.transaction.fromAmount, .zero)
        XCTAssertEqual(interpreting.transaction.fromAccountId, "")
    }

    // MARK: - Helpers

    private func decode(_ json: String) throws -> DataFixture {
        try JSONDecoder().decode(DataFixture.self, from: Data(json.utf8))
    }

    private func date(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }
}
