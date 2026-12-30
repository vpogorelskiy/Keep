import CoreDomain
import XCTest
@testable import Export

final class CSVParserTests: XCTestCase {
    private let sut = CSVParser()

    // MARK: - Happy path

    func testParse_standaloneRow() throws {
        let csv = """
        date,type,from_amount,from_currency,from_account,to_amount,to_currency,to_account,category,note,groupId,tags
        2024-01-15,expense,85.50,USD,Checking,,,,Groceries,Weekly shop,,
        """

        let result = try sut.parse(csv)

        XCTAssertEqual(result.errors, [])
        XCTAssertEqual(result.rows.count, 1)
        let row = result.rows[0]
        XCTAssertEqual(row.lineNumber, 2)
        XCTAssertEqual(row.fromAmount, 85.50)
        XCTAssertEqual(row.fromCurrency, "USD")
        XCTAssertEqual(row.type, .expense)
        XCTAssertEqual(row.fromAccount, "Checking")
        XCTAssertNil(row.toAccount)
        XCTAssertEqual(row.category, "Groceries")
        XCTAssertEqual(row.note, "Weekly shop")
        XCTAssertNil(row.groupId)
        XCTAssertEqual(row.toAmount, 0)
    }

    func testParse_crossCurrencyTransfer() throws {
        let csv = """
        date,type,from_amount,from_currency,from_account,to_amount,to_currency,to_account,category,note,groupId,tags
        2024-01-20,transfer,1000,USD,USD Cash,920,EUR,EUR Cash,,FX,,
        """

        let result = try sut.parse(csv)
        let row = try XCTUnwrap(result.rows.first)
        XCTAssertEqual(row.toAmount, 920)
        XCTAssertEqual(row.toCurrency, "EUR")
        XCTAssertEqual(row.type, .transfer)
    }

    func testParse_groupIdIsPreserved() throws {
        let csv = """
        date,type,from_amount,from_currency,from_account,to_amount,to_currency,to_account,category,note,groupId,tags
        2024-02-03,expense,42,USD,Checking,,,,Groceries,Milk,grp-7F3A,
        2024-02-03,expense,18,USD,Checking,,,,Household,Detergent,grp-7F3A,
        """

        let result = try sut.parse(csv)
        XCTAssertEqual(result.rows.map(\.groupId), ["grp-7F3A", "grp-7F3A"])
    }

    // MARK: - Tolerance

    func testParse_missingOptionalColumnsStillSucceeds() throws {
        // Third-party CSVs may omit to_amount, to_currency, groupId, tags, etc.
        let csv = """
        date,from_amount,from_currency,type,from_account,category,note
        2024-01-15,50,USD,expense,Checking,Work,Monthly payment
        """

        let result = try sut.parse(csv)
        let row = try XCTUnwrap(result.rows.first)
        XCTAssertEqual(row.type, .expense)
        XCTAssertEqual(row.fromAccount, "Checking")
        XCTAssertEqual(row.category, "Work")
        XCTAssertNil(row.groupId)
        XCTAssertEqual(row.fromAmount, 50)
        XCTAssertEqual(row.toAmount, 0)
    }

    func testParse_extraColumnsAreIgnored() throws {
        let csv = """
        date,from_amount,from_currency,type,from_account,note,foreignColumn
        2024-01-15,50,USD,expense,Checking,Paycheck,ignore-me
        """

        let result = try sut.parse(csv)
        XCTAssertEqual(result.rows.count, 1)
        XCTAssertEqual(result.errors, [])
    }

    func testParse_quotedFieldsWithCommasQuotesAndNewlines() throws {
        let csv = "date,from_amount,from_currency,type,from_account,note\n" +
            "2024-01-15,1,USD,expense,Checking,\"a \"\"quoted\"\" note, with comma\nand newline\"\n"

        let result = try sut.parse(csv)
        let row = try XCTUnwrap(result.rows.first)
        XCTAssertEqual(row.note, "a \"quoted\" note, with comma\nand newline")
    }

    // MARK: - Errors

    func testParse_missingRequiredColumnsThrows() {
        let csv = """
        from_amount,from_currency,type,from_account
        50,USD,income,Salary
        """

        XCTAssertThrowsError(try sut.parse(csv)) { error in
            guard case let .missingRequiredColumns(missing) = error as? CSVParserError else {
                return XCTFail("Expected .missingRequiredColumns, got \(error)")
            }
            XCTAssertEqual(missing, ["date"])
        }
    }

    func testParse_emptyFileThrows() {
        XCTAssertThrowsError(try sut.parse("")) { error in
            XCTAssertEqual(error as? CSVParserError, .emptyFile)
        }
    }

    func testParse_malformedRowIsCollectedButDoesNotAbort() throws {
        let csv = """
        date,from_amount,from_currency,type,from_account
        not-a-date,1,USD,expense,Checking
        2024-01-15,1,USD,expense,Checking
        """

        let result = try sut.parse(csv)

        XCTAssertEqual(result.rows.count, 1)
        XCTAssertEqual(result.errors.count, 1)
        if case .malformedRow(let lineNumber, _) = result.errors[0] {
            XCTAssertEqual(lineNumber, 2)
        } else {
            XCTFail("Expected malformed-row error")
        }
    }

    func testParse_toAmountAndToCurrencyOnExpenseRowAreIgnored() throws {
        // The parser is lenient: to_amount and to_currency in non-transfer rows are silently
        // ignored; only transfer rows use those columns.
        let csv = """
        date,from_amount,from_currency,to_amount,to_currency,type,from_account
        2024-01-15,1,USD,2,EUR,expense,Checking
        """

        let result = try sut.parse(csv)
        XCTAssertEqual(result.errors, [])
        XCTAssertEqual(result.rows.count, 1)
        XCTAssertEqual(result.rows.first?.fromAmount, 1)
    }

    func testParse_toAmountPresentWithoutToCurrencyIsFlagged() throws {
        let csv = """
        date,from_amount,from_currency,to_amount,to_currency,type,from_account
        2024-01-15,1,USD,2,,transfer,Checking
        """

        let result = try sut.parse(csv)
        XCTAssertTrue(result.rows.isEmpty)
        XCTAssertEqual(result.errors.count, 1)
    }

    func testParse_invalidDateReportsAStructuredReason() throws {
        let csv = """
        date,from_amount,from_currency,type,from_account
        not-a-date,1,USD,expense,Checking
        """

        let result = try sut.parse(csv)

        XCTAssertEqual(result.errors, [.malformedRow(lineNumber: 2, reason: .invalidDate)])
    }

    func testParse_byteOrderMarkIsIgnored() throws {
        let result = try sut.parse("\u{FEFF}date,type,from_amount,from_account\n2024-01-15,expense,1,Checking\n")

        XCTAssertEqual(result.errors, [])
        XCTAssertEqual(result.rows.count, 1)
    }

    func testParse_semicolonFileIsDetected() throws {
        let result = try sut.parse("date;type;from_amount;from_account\n2024-01-15;expense;12,50;Checking\n")

        XCTAssertEqual(result.delimiter, ";")
        XCTAssertEqual(result.rows.first?.fromAmount, 12.5)
    }

    func testParse_commaFileWithSemicolonInAFieldStaysComma() throws {
        let result = try sut.parse("date,type,from_amount,from_account,note\n2024-01-15,expense,1,Checking,a;b\n")

        XCTAssertEqual(result.delimiter, ",")
        XCTAssertEqual(result.rows.first?.note, "a;b")
    }

    func testParse_keepsRawRecordsByRowNumberIncludingFailedRows() throws {
        let csv = """
        date,from_amount,type,from_account,groupId
        bad,1,expense,Checking,g1
        """

        let result = try sut.parse(csv)

        XCTAssertEqual(result.records[2], ["bad", "1", "expense", "Checking", "g1"])
        XCTAssertEqual(result.value(of: .groupId, line: 2), "g1")
    }

    func testSerializeRecords_quotesTheFilesDelimiter() {
        let csv = CSVSerializer().serialize(records: [["a;b", "c,d"]], delimiter: ";")

        XCTAssertEqual(csv, "\"a;b\";c,d")
    }

    // MARK: - Round-trip

    func testRoundTrip_serializeThenParseProducesEquivalentRows() throws {
        let serializer = CSVSerializer()
        let account = Account(id: "a", name: "Checking", type: .bankAccount, currencyCode: "USD", initialBalance: 0)
        let category = SpendingCategory(id: "c", name: "Food")
        let transaction = Transaction(
            id: "t",
            type: .expense,
            fromAmount: 12.5,
            toAmount: 0,
            fromAccountId: account.id,
            toAccountId: "",
            categoryId: category.id,
            notes: "Lunch, with \"friends\"",
            date: CSVSchema.dateFormatter.date(from: "2024-03-01")!,
            groupId: "grp-XYZ"
        )
        let csv = serializer.serialize(
            transactions: [transaction],
            accounts: [account],
            categories: [category]
        )

        let parsed = try sut.parse(csv)
        let row = try XCTUnwrap(parsed.rows.first)
        XCTAssertEqual(row.fromAmount, 12.5)
        XCTAssertEqual(row.type, .expense)
        XCTAssertEqual(row.fromAccount, "Checking")
        XCTAssertEqual(row.category, "Food")
        XCTAssertEqual(row.note, "Lunch, with \"friends\"")
        XCTAssertEqual(row.groupId, "grp-XYZ")
    }

    // MARK: - Amounts

    func testParseAmount_localeFormatsAreExact() {
        XCTAssertEqual(CSVSchema.parseAmount("45.50"), 45.5)
        XCTAssertEqual(CSVSchema.parseAmount("1 437,86"), 1_437.86)
        XCTAssertEqual(CSVSchema.parseAmount("10\u{00A0}000,00"), 10_000)
        XCTAssertEqual(CSVSchema.parseAmount("1,234.567"), Amount(Decimal(string: "1234.567")!))
        XCTAssertEqual(CSVSchema.parseAmount("0.29")?.rawValue, 2_900)
    }

    func testParseAmount_rejectsGarbageAndOutOfRange() {
        XCTAssertNil(CSVSchema.parseAmount("12abc"))
        XCTAssertNil(CSVSchema.parseAmount(""))
        XCTAssertNil(CSVSchema.parseAmount("1e30"))
        XCTAssertNil(CSVSchema.parseAmount("10000000000000"))
    }
}
