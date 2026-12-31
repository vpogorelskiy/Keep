import CoreDomain
import Foundation
import XCTest

@testable import Export

final class ExportExampleCSVUseCaseTests: XCTestCase {

    // MARK: - File

    func testExecute_writesFileToTemporaryDirectory() async throws {
        let url = try await ExportExampleCSVUseCaseImpl().execute()
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    }

    // MARK: - Structure

    func testExecute_csvHasCorrectHeader() async throws {
        let url = try await ExportExampleCSVUseCaseImpl().execute()
        defer { try? FileManager.default.removeItem(at: url) }

        let first = try String(contentsOf: url).split(separator: "\n").first.map(String.init)
        XCTAssertEqual(first, CSVSchema.headerRow)
    }

    func testExecute_csvHasExactlyThreeDataRows() async throws {
        let url = try await ExportExampleCSVUseCaseImpl().execute()
        defer { try? FileManager.default.removeItem(at: url) }

        let result = try CSVParser().parse(String(contentsOf: url))
        XCTAssertEqual(result.errors, [])
        XCTAssertEqual(result.rows.count, 3)
    }

    func testExecute_rowTypesAreIncomeExpenseTransfer() async throws {
        let url = try await ExportExampleCSVUseCaseImpl().execute()
        defer { try? FileManager.default.removeItem(at: url) }

        let rows = try CSVParser().parse(String(contentsOf: url)).rows
        XCTAssertEqual(rows.map(\.type), [.income, .expense, .transfer])
    }

    // MARK: - Category

    func testExecute_expenseRowHierarchyCategory() async throws {
        let url = try await ExportExampleCSVUseCaseImpl().execute()
        defer { try? FileManager.default.removeItem(at: url) }

        let rows = try CSVParser().parse(String(contentsOf: url)).rows
        let expense = try XCTUnwrap(rows.first(where: { $0.type == .expense }))
        XCTAssertEqual(expense.category, "Food|Groceries")
    }

    // MARK: - Tags

    func testExecute_expenseRowHasTwoTags() async throws {
        let url = try await ExportExampleCSVUseCaseImpl().execute()
        defer { try? FileManager.default.removeItem(at: url) }

        let rows = try CSVParser().parse(String(contentsOf: url)).rows
        let expense = try XCTUnwrap(rows.first(where: { $0.type == .expense }))
        XCTAssertEqual(expense.tags, ["food", "essentials"])
    }

    func testExecute_incomeRowHasSalaryTag() async throws {
        let url = try await ExportExampleCSVUseCaseImpl().execute()
        defer { try? FileManager.default.removeItem(at: url) }

        let rows = try CSVParser().parse(String(contentsOf: url)).rows
        let income = try XCTUnwrap(rows.first(where: { $0.type == .income }))
        XCTAssertEqual(income.tags, ["salary"])
    }

    func testExecute_transferRowHasNoTags() async throws {
        let url = try await ExportExampleCSVUseCaseImpl().execute()
        defer { try? FileManager.default.removeItem(at: url) }

        let rows = try CSVParser().parse(String(contentsOf: url)).rows
        let transfer = try XCTUnwrap(rows.first(where: { $0.type == .transfer }))
        XCTAssertEqual(transfer.tags, [])
    }

    // MARK: - Account mapping

    func testExecute_incomeToAccountIsEmpty() async throws {
        let url = try await ExportExampleCSVUseCaseImpl().execute()
        defer { try? FileManager.default.removeItem(at: url) }

        let rows = try CSVParser().parse(String(contentsOf: url)).rows
        let income = try XCTUnwrap(rows.first(where: { $0.type == .income }))
        XCTAssertNil(income.toAccount, "Income rows should not populate to_account")
    }

    func testExecute_transferRowHasBothAccounts() async throws {
        let url = try await ExportExampleCSVUseCaseImpl().execute()
        defer { try? FileManager.default.removeItem(at: url) }

        let rows = try CSVParser().parse(String(contentsOf: url)).rows
        let transfer = try XCTUnwrap(rows.first(where: { $0.type == .transfer }))
        XCTAssertEqual(transfer.fromAccount, "Main Checking")
        XCTAssertEqual(transfer.toAccount, "Savings")
    }
}
