import Assets
import CoreDomain
@testable import Export
import ExportApi
import Foundation
import TestSupport
import TransactionsApi
import XCTest

// MARK: - Tests

final class ImportTransactionsUseCaseTests: XCTestCase {
    // MARK: - Private Variables

    private var deps: StubDeps!

    // MARK: - Lifecycle

    override func setUp() {
        super.setUp()
        deps = StubDeps()
    }

    override func tearDown() {
        deps = nil
        super.tearDown()
    }

    // MARK: - Writing

    func testImport_standaloneExpense_isCreated() async throws {
        let result = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Checking,,,,Groceries,Test note,,
        """)

        XCTAssertEqual(result.imported, 1)
        XCTAssertEqual(result.issues, [])
        XCTAssertEqual(deps.transactions.created.count, 1)
        XCTAssertEqual(deps.transactions.created[0].type, .expense)
        XCTAssertEqual(deps.transactions.created[0].fromAmount, 50)
    }

    func testImport_tagsArePreserved() async throws {
        _ = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Checking,,,,,,,, food|essentials
        """)

        XCTAssertEqual(deps.transactions.created[0].tags, ["food", "essentials"])
    }

    func testImport_split_savesItsPartsUnderOneNewGroupId() async throws {
        let result = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,Food,,,g1,
        2024-01-15,expense,20,USD,Checking,,,,Gifts,,,g1,
        """)

        XCTAssertEqual(result.imported, 2)
        let call = try XCTUnwrap(deps.saveGroup.calls.first)
        XCTAssertEqual(deps.saveGroup.calls.count, 1)
        XCTAssertEqual(call.parts.map(\.fromAmount), [30, 20])
        XCTAssertNotEqual(call.groupId, "g1", "the file's group id isn't reused: an import never joins an existing split")
        XCTAssertTrue(call.parts.allSatisfy { $0.groupId == call.groupId })
        XCTAssertFalse(call.isEditing)
    }

    func testImport_tagsAreNormalized() async throws {
        _ = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Checking,,,,,,,, Food|FOOD|Essentials
        """)

        XCTAssertEqual(deps.transactions.created[0].tags, ["food", "essentials"])
    }

    func testImport_splitPartsShareTheLongestTextsAndEveryTag() async throws {
        _ = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,Food,Card,Costco run,g1,Costco|weekly
        2024-01-15,expense,20,USD,Checking,,,,Gifts,Paid by card,Costco,g1,costco|Birthday
        """)

        let call = try XCTUnwrap(deps.saveGroup.calls.first)
        XCTAssertEqual(call.parts.count, 2)
        for part in call.parts {
            XCTAssertEqual(part.tags, ["costco", "weekly", "birthday"])
            XCTAssertEqual(part.description, "Costco run")
            XCTAssertEqual(part.notes, "Paid by card")
        }
    }

    func testImport_newAccountWithoutCurrency_usesDefaultCurrency() async throws {
        deps.defaultCurrencyCode = "EUR"

        _ = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,,Brand New,,,,,,,
        """)

        XCTAssertEqual(deps.accounts.created.map(\.currencyCode), ["EUR"])
    }

    func testImport_semicolonFileWithByteOrderMark_isRead() async throws {
        let header = CSVSchema.headerColumns.joined(separator: ";")
        let result = try await importFile("\u{FEFF}\(header)\n2024-01-15;expense;12,50;USD;Checking;;;;;;;\n")

        XCTAssertEqual(result.imported, 1)
        XCTAssertEqual(deps.transactions.created[0].fromAmount, Amount(string: "12.50"))
    }

    // MARK: - Import, then export

    /// Runs on iOS and on Android: the same file must give the same rows on both.
    func testImport_mixedFile_isExportedBackAsTheSameRows() async throws {
        let rows = [
            "2026-12-05,income,,,,3000,USD,Checking,Bonus,Year end,\"Acme, Inc.\",,work",
            "2026-12-08,expense,12.5,EUR,Euro Wallet,,,,Coffee,\"He said \"\"hi\"\"\",Café Zürich,,food|travel",
            "2026-12-12,transfer,100,USD,Checking,92.5,EUR,Euro Wallet,,Exchange,,,",
            "2026-12-10,expense,30.25,USD,Cash,,,,Coffee,,Market,split-1,home",
            "2026-12-10,expense,9.75,USD,Cash,,,,Gifts,,Market,split-1,home"
        ]
        let brokenRow = "2026-12-13,expense,abc,USD,Cash,,,,Coffee,broken row,,,"

        let result = try await importFile(([CSVSchema.headerRow] + rows + [brokenRow]).joined(separator: "\n"))

        XCTAssertEqual(result.imported, 5)
        XCTAssertEqual(result.issues.count, 1)
        let split = try XCTUnwrap(deps.saveGroup.calls.first)
        let accounts = [deps.accounts.checking, deps.accounts.savings] + deps.accounts.created
        let exported = CSVSerializer().serialize(
            transactions: deps.transactions.created + split.parts,
            accounts: accounts,
            categories: deps.categories.created
        )
        // An import gives a split a new id.
        let expected = ([CSVSchema.headerRow] + rows).joined(separator: "\n")
        XCTAssertEqual(exported.replacingOccurrences(of: split.groupId, with: "split-1"), expected)
    }

    // MARK: - New and existing items

    func testImport_rowsSharingANewAccountAndCategory_createEachOnce() async throws {
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,Revolut,,,,Coffee,,,
        2024-01-16,income,,,,7,USD,Revolut,Coffee,,,
        2024-01-17,transfer,3,USD,Checking,3,USD,Revolut,,,,
        """)

        _ = try await run(preview, options: ImportOptions())

        XCTAssertEqual(preview.newAccounts, ["Revolut"])
        XCTAssertEqual(preview.newCategories, ["Coffee"])
        XCTAssertEqual(deps.accounts.created.count, 1)
        XCTAssertEqual(deps.categories.created.count, 1)
        let accountId = try XCTUnwrap(deps.accounts.created.first?.id)
        let created = deps.transactions.created
        XCTAssertEqual(created.map(\.type), [.expense, .income, .transfer])
        XCTAssertEqual(created[0].fromAccountId, accountId)
        XCTAssertEqual(created[1].toAccountId, accountId)
        XCTAssertEqual(created[2].toAccountId, accountId)
    }

    func testImport_existingCategoriesAreReusedWithCreateCategoriesOff() async throws {
        let food = SpendingCategory(id: "food", name: "Food")
        let travel = SpendingCategory(id: "travel", name: "Travel")
        let taxi = SpendingCategory(id: "taxi", name: "Taxi", parentCategoryId: travel.id)
        deps.categories.existing = [food, travel, taxi]
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,Checking,,,,Food,,,
        2024-01-16,expense,6,USD,Checking,,,,Travel|Taxi,,,
        """)

        let result = try await run(preview, options: ImportOptions(createCategories: false))

        XCTAssertEqual(preview.newCategories, [])
        XCTAssertEqual(result?.imported, 2)
        XCTAssertTrue(deps.categories.created.isEmpty)
        XCTAssertEqual(deps.transactions.created.map(\.categoryId), [food.id, taxi.id])
    }

    func testImport_newChildOfAnExistingCategory_usesThatParent() async throws {
        let travel = SpendingCategory(id: "travel", name: "Travel")
        deps.categories.existing = [travel]
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,Checking,,,,Travel|Flights,,,
        """)

        _ = try await run(preview, options: ImportOptions())

        XCTAssertEqual(deps.categories.created.map(\.name), ["Flights"])
        XCTAssertEqual(deps.categories.created.first?.parentCategoryId, travel.id)
    }

    func testImport_newNestedCategory_createsTheChainAndShowsThePath() async throws {
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,Checking,,,,Trips|Hotels,,,
        """)

        _ = try await run(preview, options: ImportOptions())

        XCTAssertEqual(preview.newCategories, ["Trips › Hotels"])
        XCTAssertEqual(deps.categories.created.map(\.name), ["Trips", "Hotels"])
        XCTAssertEqual(deps.categories.created.last?.parentCategoryId, deps.categories.created.first?.id)
    }

    func testImport_newCategoryOnIncomeRow_isAnIncomeCategory() async throws {
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-16,income,,,,7,USD,Checking,Bonus,,,
        """)

        _ = try await run(preview, options: ImportOptions())

        XCTAssertEqual(deps.categories.created.first?.type, .income)
    }

    // MARK: - Preview

    func testPreview_writesNothingAndDescribesTheFile() async throws {
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Revolut,,,,Coffee,,,
        2024-02-20,income,,,,70,USD,Checking,,,,
        bad-date,expense,1,USD,Checking,,,,,,,
        """)

        XCTAssertEqual(preview.rowCount, 3)
        XCTAssertEqual(preview.newAccounts, ["Revolut"])
        XCTAssertEqual(preview.newCategories, ["Coffee"])
        XCTAssertEqual(preview.issues, [ImportRowIssue(lineNumber: 4, reason: .invalidDate)])
        XCTAssertEqual(preview.importableRowCount(options: ImportOptions()), 2)
        XCTAssertTrue(deps.transactions.created.isEmpty)
        XCTAssertTrue(deps.accounts.created.isEmpty)
        XCTAssertTrue(deps.categories.created.isEmpty)
    }

    func testPreview_missingColumns_throwsNamedColumns() async throws {
        await assertPreviewThrows(.missingColumns(["type"]), csv: "date,from_amount\n2024-01-15,5\n")
    }

    func testPreview_headerOnly_throwsEmptyFile() async throws {
        await assertPreviewThrows(.emptyFile, csv: "\(CSVSchema.headerRow)\n")
    }

    func testPreview_invalidEncoding_throwsUnreadable() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".csv")
        try Data([0xFF, 0xFE, 0x00, 0xD8]).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        do {
            _ = try await makeSUT().preview(fileURL: url)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ImportTransactionsError, .fileUnreadable)
        }
    }

    // MARK: - Skip rules

    func testImport_createAccountsOff_skipsRowWithUnknownAccount() async throws {
        let result = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Unknown,,,,,,,
        2024-01-16,expense,10,USD,Checking,,,,,,,
        """, options: ImportOptions(createAccounts: false))

        XCTAssertEqual(result.imported, 1)
        XCTAssertEqual(result.skippedMissingItems, 1)
        XCTAssertTrue(deps.accounts.created.isEmpty)
    }

    func testImport_createAccountsOff_skipsTransferToUnknownAccount() async throws {
        let result = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,transfer,50,USD,Checking,50,USD,Unknown,,,,
        """, options: ImportOptions(createAccounts: false))

        XCTAssertEqual(result.imported, 0)
        XCTAssertEqual(result.skippedMissingItems, 1)
        XCTAssertTrue(deps.accounts.created.isEmpty)
    }

    func testImport_createCategoriesOff_skipsRowWithUnknownCategory() async throws {
        let result = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Checking,,,,Unknown,,,
        """, options: ImportOptions(createCategories: false))

        XCTAssertEqual(result.skippedMissingItems, 1)
        XCTAssertTrue(deps.categories.created.isEmpty)
    }

    func testImport_createAccountsOff_skipsWholeSplit() async throws {
        let result = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Unknown,,,,,,,g1,
        2024-01-15,expense,20,USD,Unknown,,,,,,,g1,
        """, options: ImportOptions(createAccounts: false))

        XCTAssertEqual(result.skippedMissingItems, 2)
        XCTAssertTrue(deps.saveGroup.calls.isEmpty)
    }

    // MARK: - Duplicates

    func testPreview_sameDayDifferentTime_isDuplicate() async throws {
        deps.transactions.existing = [makeExisting(day: "2024-01-15T17:42:00Z", amount: 50)]

        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Checking,,,,,Coffee,,
        """)

        XCTAssertEqual(preview.duplicates.count, 1)
        XCTAssertEqual(preview.duplicates[0].lineNumber, 2)
        XCTAssertEqual(preview.importableRowCount(options: ImportOptions()), 0)
    }

    func testPreview_differentAmountDayOrAccount_isNotDuplicate() async throws {
        deps.transactions.existing = [makeExisting(day: "2024-01-15T12:00:00Z", amount: 50)]

        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,51,USD,Checking,,,,,,,
        2024-01-20,expense,50,USD,Checking,,,,,,,
        2024-01-15,expense,50,USD,Savings,,,,,,,
        """)

        XCTAssertTrue(preview.duplicates.isEmpty)
    }

    func testPreview_oneExistingTransaction_matchesOnlyOneRow() async throws {
        deps.transactions.existing = [makeExisting(day: "2024-01-15T12:00:00Z", amount: 50)]

        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Checking,,,,,,,
        2024-01-15,expense,50,USD,Checking,,,,,,,
        """)

        XCTAssertEqual(preview.duplicates.count, 1)
        XCTAssertEqual(preview.importableRowCount(options: ImportOptions()), 1)
    }

    func testPreview_severalMatches_showsTheClosestOne() async throws {
        deps.transactions.existing = [
            makeExisting(id: "other", day: "2024-01-15T12:00:00Z", amount: 50, notes: "Taxi"),
            makeExisting(id: "closest", day: "2024-01-15T12:00:00Z", amount: 50, notes: "Coffee")
        ]

        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Checking,,,,,Coffee,,
        """)

        XCTAssertEqual(preview.duplicates[0].existingTransaction.title, "Coffee")
    }

    func testImport_duplicateSkippedByDefault() async throws {
        deps.transactions.existing = [makeExisting(day: "2024-01-15T12:00:00Z", amount: 50)]

        let result = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Checking,,,,,,,
        """)

        XCTAssertEqual(result.imported, 0)
        XCTAssertEqual(result.skippedDuplicates, 1)
        XCTAssertTrue(deps.transactions.created.isEmpty)
    }

    func testImport_duplicateImportedWhenChosen() async throws {
        deps.transactions.existing = [makeExisting(day: "2024-01-15T12:00:00Z", amount: 50)]
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,50,USD,Checking,,,,,,,
        """)

        let result = try await run(preview, options: ImportOptions(importedDuplicateUnitIds: preview.duplicateUnitIds))

        XCTAssertEqual(result?.imported, 1)
        XCTAssertEqual(deps.transactions.created.count, 1)
    }

    func testPreview_incomeMatchesOnItsAccountAndAmount() async throws {
        deps.transactions.existing = [makeExisting(day: "2024-01-15T12:00:00Z", amount: 70, type: .income)]

        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,income,,,,70,USD,Checking,,,,
        """)

        XCTAssertEqual(preview.duplicates.count, 1)
    }

    func testPreview_transferMatchesOnBothAccounts() async throws {
        deps.transactions.existing = [makeExisting(day: "2024-01-15T12:00:00Z", amount: 50, type: .transfer, toAccountId: "savings-id")]

        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,transfer,50,USD,Checking,50,USD,Savings,,,,
        """)

        XCTAssertEqual(preview.duplicates.count, 1)
    }

    func testPreview_transferToAnotherAccountIsNotADuplicate() async throws {
        deps.transactions.existing = [makeExisting(day: "2024-01-15T12:00:00Z", amount: 50, type: .transfer, toAccountId: "other-id")]

        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,transfer,50,USD,Checking,50,USD,Savings,,,,
        """)

        XCTAssertTrue(preview.duplicates.isEmpty)
    }

    func testPreview_fullyMatchedSplitIsOneDuplicateUnit() async throws {
        deps.transactions.existing = [
            makeExisting(day: "2024-01-15T12:00:00Z", amount: 30),
            makeExisting(day: "2024-01-15T12:00:00Z", amount: 20)
        ]

        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,,,,g1,
        2024-01-15,expense,20,USD,Checking,,,,,,,g1,
        """)

        XCTAssertEqual(preview.units.map(\.isDuplicate), [true])
        XCTAssertEqual(preview.duplicates.count, 2)
        XCTAssertEqual(Set(preview.duplicates.map(\.unitId)).count, 1)
        XCTAssertEqual(preview.importableRowCount(options: ImportOptions()), 0)
    }

    func testPreview_halfMatchedSplitIsNotADuplicate() async throws {
        deps.transactions.existing = [makeExisting(day: "2024-01-15T12:00:00Z", amount: 30)]

        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,,,,g1,
        2024-01-15,expense,20,USD,Checking,,,,,,,g1,
        """)

        XCTAssertEqual(preview.units.map(\.isDuplicate), [false])
        XCTAssertTrue(preview.duplicates.isEmpty)
    }

    func testPreview_halfMatchedSplitLeavesItsMatchForALaterRow() async throws {
        deps.transactions.existing = [makeExisting(day: "2024-01-15T12:00:00Z", amount: 30)]

        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,,,,g1,
        2024-01-15,expense,20,USD,Checking,,,,,,,g1,
        2024-01-15,expense,30,USD,Checking,,,,,,,,
        """)

        XCTAssertEqual(preview.duplicates.map(\.lineNumber), [4])
    }

    // MARK: - Issues and splits

    func testPreview_splitWithBadRow_failsAsAWhole() async throws {
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,,,,g1,
        bad-date,expense,20,USD,Checking,,,,,,,g1,
        """)

        XCTAssertEqual(preview.issues, [
            ImportRowIssue(lineNumber: 2, reason: .otherRowInSplitFailed),
            ImportRowIssue(lineNumber: 3, reason: .invalidDate)
        ])
        XCTAssertEqual(preview.importableRowCount(options: ImportOptions()), 0)
    }

    func testImport_splitWithBadRow_savesNothing() async throws {
        _ = try await importFile("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,,,,g1,
        bad-date,expense,20,USD,Checking,,,,,,,g1,
        """)

        XCTAssertTrue(deps.saveGroup.calls.isEmpty)
    }

    func testPreview_splitAcrossAccounts_isAnIssue() async throws {
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,,,,g1,
        2024-01-15,expense,20,USD,Savings,,,,,,,g1,
        """)

        XCTAssertEqual(preview.issues.map(\.reason), [.inconsistentSplit, .inconsistentSplit])
    }

    func testIssuesFile_keepsRowsAndSeparatorAndAddsColumns() async throws {
        let header = CSVSchema.headerColumns.joined(separator: ";")
        let preview = try await makePreview("\(header)\nbad-date;expense;1,5;USD;Checking;;;;;;;\n2024-01-15;expense;2;USD;Checking;;;;;;;\n")

        let url = try await makeSUT().writeIssuesFile(preview: preview, issues: preview.issues)
        defer { try? FileManager.default.removeItem(at: url) }
        let lines = try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n")
        let fields = lines[1].components(separatedBy: ";")

        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[0], "\(header);row;issue")
        XCTAssertEqual(Array(fields.prefix(5)), ["bad-date", "expense", "1,5", "USD", "Checking"])
        XCTAssertEqual(fields[13], "2")
        XCTAssertEqual(fields[14], Strings.Export.issueReason(.invalidDate))
    }

    func testIssuesFile_fixedFileImportsWithTheExtraColumns() async throws {
        let result = try await importFile("""
        \(CSVSchema.headerRow),row,issue
        2024-01-15,expense,5,USD,Checking,,,,,,,,,14,Amount isn't a number
        """)

        XCTAssertEqual(result.imported, 1)
        XCTAssertEqual(result.issues, [])
    }

    func testIssuesFile_doesNotRepeatExtraColumnsOnSecondPass() async throws {
        let preview = try await makePreview("""
        \(CSVSchema.headerRow),row,issue
        bad-date,expense,5,USD,Checking,,,,,,,,,14,Old reason
        """)

        let url = try await makeSUT().writeIssuesFile(preview: preview, issues: preview.issues)
        defer { try? FileManager.default.removeItem(at: url) }
        let header = try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n")[0]

        XCTAssertEqual(header, "\(CSVSchema.headerRow),row,issue")
    }

    // MARK: - Cancellation

    func testCancel_removesEverythingWritten() async throws {
        let token = ImportCancellationToken()
        deps.saveGroup.onExecute = { token.cancel() }
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,New Account,,,,New Category,,,
        2024-01-16,expense,30,USD,Checking,,,,,,,g1,
        2024-01-16,expense,20,USD,Checking,,,,,,,g1,
        """)

        let events = try await collectEvents(preview, token: token)

        XCTAssertEqual(events.last, .cancelled)
        XCTAssertFalse(deps.transactions.deletedIds.isEmpty)
        XCTAssertEqual(Set(deps.transactions.deletedIds), Set(deps.transactions.created.map(\.id) + deps.saveGroup.allIds))
        XCTAssertEqual(deps.accounts.deletedIds, deps.accounts.created.map(\.id))
        XCTAssertEqual(deps.categories.deletedIds, deps.categories.created.map(\.id))
    }

    func testCancel_beforeWriting_writesNothing() async throws {
        let token = ImportCancellationToken()
        token.cancel()
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,New Account,,,,New Category,,,
        """)

        let events = try await collectEvents(preview, token: token)

        XCTAssertEqual(events.last, .cancelled)
        XCTAssertTrue(deps.accounts.created.isEmpty)
        XCTAssertTrue(deps.categories.created.isEmpty)
        XCTAssertTrue(deps.transactions.created.isEmpty)
    }

    func testSplitSaveFailure_reportsItsRowsUndoesItAndKeepsTheOthers() async throws {
        deps.saveGroup.failingCall = 0
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,,,,g1,
        2024-01-15,expense,20,USD,Checking,,,,,,,g1,
        2024-01-16,expense,10,USD,Checking,,,,,,,g2,
        2024-01-16,expense,5,USD,Checking,,,,,,,g2,
        """)

        let result = try await run(preview, options: ImportOptions())

        XCTAssertEqual(result?.imported, 2)
        XCTAssertEqual(result?.issues, [
            ImportRowIssue(lineNumber: 2, reason: .saveFailed),
            ImportRowIssue(lineNumber: 3, reason: .saveFailed)
        ])
        let failed = deps.saveGroup.calls[0]
        XCTAssertEqual(Set(deps.transactions.deletedIds), Set(failed.parts.map(\.id)))
    }

    func testSplitSaveFailure_whenUndoFails_reportsLeftovers() async throws {
        deps.saveGroup.failingCall = 0
        deps.transactions.deleteError = TestError.generic
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,,,,g1,
        2024-01-15,expense,20,USD,Checking,,,,,,,g1,
        """)

        let result = try await run(preview, options: ImportOptions())

        XCTAssertEqual(result?.hasLeftovers, true)
    }

    func testSplitSaveFailure_whenUndoSucceeds_hasNoLeftovers() async throws {
        deps.saveGroup.failingCall = 0
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,30,USD,Checking,,,,,,,g1,
        2024-01-15,expense,20,USD,Checking,,,,,,,g1,
        """)

        let result = try await run(preview, options: ImportOptions())

        XCTAssertEqual(result?.hasLeftovers, false)
    }

    func testResult_mergesParseIssuesAndSaveFailuresInRowOrder() async throws {
        deps.saveGroup.failingCall = 0
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        bad-date,expense,5,USD,Checking,,,,,,,
        2024-01-15,expense,5,USD,Checking,,,,,,,
        2024-01-16,expense,30,USD,Checking,,,,,,,g1,
        2024-01-16,expense,20,USD,Checking,,,,,,,g1,
        """)

        let result = try await run(preview, options: ImportOptions())

        XCTAssertEqual(result?.imported, 1)
        XCTAssertEqual(result?.issues, [
            ImportRowIssue(lineNumber: 2, reason: .invalidDate),
            ImportRowIssue(lineNumber: 4, reason: .saveFailed),
            ImportRowIssue(lineNumber: 5, reason: .saveFailed)
        ])
    }

    func testFailure_afterBatchPartlySaved_removesThoseTransactions() async throws {
        deps.transactions.failsAfterWriting = true
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,Checking,,,,,,,
        """)

        do {
            _ = try await collectEvents(preview, token: ImportCancellationToken())
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? TestError, .generic)
            XCTAssertEqual(deps.transactions.deletedIds, deps.transactions.created.map(\.id))
            XCTAssertFalse(deps.transactions.deletedIds.isEmpty)
        }
    }

    func testFailure_whileCreatingAccounts_removesPartlySavedAccounts() async throws {
        deps.accounts.failsAfterWriting = true
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,New Account,,,,New Category,,,
        """)

        do {
            _ = try await collectEvents(preview, token: ImportCancellationToken())
            XCTFail("Expected an error")
        } catch {
            XCTAssertFalse(deps.accounts.deletedIds.isEmpty)
            XCTAssertEqual(deps.accounts.deletedIds, deps.accounts.created.map(\.id))
            XCTAssertEqual(deps.categories.deletedIds, deps.categories.created.map(\.id))
        }
    }

    func testRollback_keepsGoingAfterAnAccountCantBeRemoved() async throws {
        let token = ImportCancellationToken()
        deps.saveGroup.onExecute = { token.cancel() }
        deps.accounts.deleteError = TestError.generic
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,New Account,,,,New Category,,,
        2024-01-16,expense,30,USD,Checking,,,,,,,g1,
        2024-01-16,expense,20,USD,Checking,,,,,,,g1,
        """)

        do {
            _ = try await collectEvents(preview, token: token)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ImportTransactionsError, .rollbackIncomplete)
            XCTAssertEqual(deps.categories.deletedIds, deps.categories.created.map(\.id))
        }
    }

    func testRollback_keepsAccountsWhenTransactionsCantBeRemoved() async throws {
        deps.transactions.failsAfterWriting = true
        deps.transactions.deleteError = TestError.generic
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,New Account,,,,New Category,,,
        """)

        do {
            _ = try await collectEvents(preview, token: ImportCancellationToken())
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ImportTransactionsError, .rollbackIncomplete)
            XCTAssertTrue(deps.accounts.deletedIds.isEmpty)
            XCTAssertTrue(deps.categories.deletedIds.isEmpty)
        }
    }

    func testFailure_removesEverythingWritten() async throws {
        deps.transactions.batchError = TestError.generic
        let preview = try await makePreview("""
        \(CSVSchema.headerRow)
        2024-01-15,expense,5,USD,New Account,,,,New Category,,,
        """)

        do {
            _ = try await collectEvents(preview, token: ImportCancellationToken())
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(deps.accounts.deletedIds, deps.accounts.created.map(\.id))
            XCTAssertEqual(deps.categories.deletedIds, deps.categories.created.map(\.id))
        }
    }
}

// MARK: - Private Methods
private extension ImportTransactionsUseCaseTests {
    func makeSUT() -> ImportTransactionsUseCaseImpl {
        ImportTransactionsUseCaseImpl(deps: deps)
    }

    func writeCSV(_ content: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".csv")
        try XCTUnwrap(content.data(using: .utf8)).write(to: url)
        return url
    }

    func makePreview(_ csv: String) async throws -> ImportPreview {
        let url = try writeCSV(csv)
        defer { try? FileManager.default.removeItem(at: url) }
        return try await makeSUT().preview(fileURL: url)
    }

    func assertPreviewThrows(_ expected: ImportTransactionsError, csv: String) async {
        do {
            _ = try await makePreview(csv)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ImportTransactionsError, expected)
        }
    }

    func collectEvents(_ preview: ImportPreview, token: ImportCancellationToken) async throws -> [ImportProgressEvent] {
        var events: [ImportProgressEvent] = []
        for try await event in makeSUT().execute(preview: preview, options: ImportOptions(), cancellation: token) {
            events.append(event)
        }
        return events
    }

    func run(_ preview: ImportPreview, options: ImportOptions) async throws -> ImportResult? {
        for try await event in makeSUT().execute(preview: preview, options: options, cancellation: ImportCancellationToken()) {
            if case .completed(let result) = event { return result }
        }
        return nil
    }

    func importFile(_ csv: String, options: ImportOptions = ImportOptions()) async throws -> ImportResult {
        let preview = try await makePreview(csv)
        let result = try await run(preview, options: options)
        return try XCTUnwrap(result)
    }

    func makeExisting(
        id: String = UUID().uuidString,
        day: String,
        amount: Amount,
        type: TransactionType = .expense,
        toAccountId: String = "",
        notes: String? = nil
    ) -> Transaction {
        Transaction(
            id: id,
            type: type,
            fromAmount: type == .income ? 0 : amount,
            toAmount: type == .income ? amount : 0,
            fromAccountId: type == .income ? "" : "checking-id",
            toAccountId: type == .income ? "checking-id" : toAccountId,
            notes: notes,
            date: ISO8601DateFormatter().date(from: day) ?? Date()
        )
    }
}

// MARK: - Stubs & Spies

private enum TestError: Error {
    case generic
}

private final class StubDeps: ImportTransactionsUseCaseImplDeps, @unchecked Sendable {
    let transactions = SpyTransactionRepository()
    let accounts = StubAccountRepository()
    let categories = SpyCategoryRepository()
    let saveGroup = SpySaveGroupTransactionUseCase()

    var defaultCurrencyCode = "USD"
    var transactionRepository: TransactionRepository { transactions }
    var accountRepository: AccountRepository { accounts }
    var categoryRepository: CategoryRepository { categories }
    var saveGroupTransactionUseCase: any SaveGroupTransactionUseCase { saveGroup }
}

private final class SpyTransactionRepository: TransactionRepository, @unchecked Sendable {
    var created: [Transaction] = []
    var deletedIds: [String] = []
    var existing: [Transaction] = []
    var batchError: Error?
    /// Saves the rows, then fails, like a local store commit followed by a failed Automerge write.
    var failsAfterWriting = false
    var deleteError: Error?

    func transactionsUpdates() -> AsyncStream<[Transaction]> { .just([]) }

    func getTransactions() async throws -> [Transaction] { existing }
    func getTransactions(from: Date, to: Date) async throws -> [Transaction] { [] }
    func getTransactions(accountId: String) async throws -> [Transaction] { [] }
    func getTransactions(categoryId: String) async throws -> [Transaction] { [] }
    func getTransactions(predicates: [TransactionPredicate]) async throws -> [Transaction] {
        existing.filter { transaction in predicates.allSatisfy { $0.matches(transaction) } }
    }
    func countTransactions() async throws -> Int { created.count }
    func getTransaction(id: String) async throws -> Transaction? { nil }
    func getTransactions(ids: [String]) async throws -> [Transaction] { [] }
    func searchTransactions(query: String) async throws -> [Transaction] { [] }
    func createTransaction(_ transaction: Transaction) async throws { created.append(transaction) }
    func updateTransaction(_ transaction: Transaction) async throws {}
    func deleteTransaction(id: String) async throws {}
    func performBatch(_ operations: [TransactionBatchOperation], onProgress: (@Sendable (Int, Int) -> Void)?) async throws {
        let isCreate = operations.contains { if case .create = $0 { true } else { false } }
        if let batchError, isCreate { throw batchError }
        if let deleteError, !isCreate { throw deleteError }
        for (index, operation) in operations.enumerated() {
            switch operation {
            case .create(let transaction):
                created.append(transaction)
            case .delete(let id):
                deletedIds.append(id)
            case .update, .reassignCategory:
                break
            }
            onProgress?(index + 1, 0)
        }
        if failsAfterWriting, isCreate { throw TestError.generic }
    }
}

private final class StubAccountRepository: AccountRepository, @unchecked Sendable {
    let checking = Account(id: "checking-id", name: "Checking", type: .bankAccount, currencyCode: "USD", initialBalance: 0)
    let savings = Account(id: "savings-id", name: "Savings", type: .bankAccount, currencyCode: "USD", initialBalance: 0)
    var created: [Account] = []
    var deletedIds: [String] = []
    var failsAfterWriting = false
    var deleteError: Error?

    func accountsUpdates() -> AsyncStream<[Account]> { .just([checking, savings]) }

    func getAccounts() async throws -> [Account] { [checking, savings] }
    func getAccount(id: String) async throws -> Account? { nil }
    func createAccount(_ account: Account) async throws {}
    func createAccounts(_ accounts: [Account]) async throws {
        created.append(contentsOf: accounts)
        if failsAfterWriting, !accounts.isEmpty { throw TestError.generic }
    }
    func updateAccount(_ account: Account) async throws {}
    func deleteAccount(id: String) async throws {
        if let deleteError { throw deleteError }
        deletedIds.append(id)
    }
    func getTotalBalance(baseCurrency: String) async throws -> Money { Money(amount: 0, currencyCode: baseCurrency) }
}

private final class SpyCategoryRepository: CategoryRepository, @unchecked Sendable {
    var existing: [SpendingCategory] = []
    var created: [SpendingCategory] = []
    var deletedIds: [String] = []

    func categoriesUpdates() -> AsyncStream<[SpendingCategory]> { .just([]) }

    func getCategories() async throws -> [SpendingCategory] { existing }
    func getTopLevelCategories() async throws -> [SpendingCategory] { [] }
    func getSubcategories(parentId: String) async throws -> [SpendingCategory] { [] }
    func getCategory(id: String) async throws -> SpendingCategory? { nil }
    func createCategory(_ category: SpendingCategory) async throws { created.append(category) }
    func createCategories(_ categories: [SpendingCategory]) async throws { created.append(contentsOf: categories) }
    func restoreCategories(_ categories: [SpendingCategory]) async throws {}
    func updateCategory(_ category: SpendingCategory) async throws {}
    func deleteCategory(id: String) async throws {}
    func deleteCategories(ids: [String]) async throws { deletedIds.append(contentsOf: ids) }
}

private final class SpySaveGroupTransactionUseCase: SaveGroupTransactionUseCase, @unchecked Sendable {
    var calls: [(groupId: String, parts: [Transaction], isEditing: Bool)] = []
    var onExecute: (() -> Void)?
    /// The index of the call that fails, after recording it.
    var failingCall: Int?

    var allIds: [String] {
        calls.flatMap { $0.parts.map(\.id) }
    }

    func execute(groupId: String, parts: [Transaction], isEditing: Bool) async throws {
        calls.append((groupId: groupId, parts: parts, isEditing: isEditing))
        if failingCall == calls.count - 1 { throw TestError.generic }
        onExecute?()
    }
}
