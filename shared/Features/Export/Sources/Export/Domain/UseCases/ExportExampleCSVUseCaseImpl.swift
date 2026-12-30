import CoreDomain
import ExportApi
import Foundation

public struct ExportExampleCSVUseCaseImpl: ExportExampleCSVUseCase {
    // MARK: - Constructors

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    // MARK: - Public Methods

    public func execute() async throws -> URL {
        let url = fileManager.temporaryDirectory.appendingPathComponent("keep_example.csv")
        guard let data = Self.exampleCSV.data(using: .utf8) else {
            throw ExportExampleCSVError.encodingFailed
        }
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - Private Variables

    private let fileManager: FileManager
}

// MARK: - Errors

public enum ExportExampleCSVError: Error {
    case encodingFailed
}

// MARK: - Private Methods

private extension ExportExampleCSVUseCaseImpl {
    static let exampleCSV: String = {
        let checking = Account(id: "ex-checking", name: "Main Checking", type: .bankAccount, currencyCode: "USD", initialBalance: 0)
        let savings = Account(id: "ex-savings", name: "Savings", type: .bankAccount, currencyCode: "USD", initialBalance: 0)

        let salary = SpendingCategory(id: "ex-salary", name: "Salary", type: .income)
        let food = SpendingCategory(id: "ex-food", name: "Food")
        let groceries = SpendingCategory(id: "ex-groceries", name: "Groceries", parentCategoryId: food.id)

        let jan15 = CSVSchema.dateFormatter.date(from: "2024-01-15")!
        let jan16 = CSVSchema.dateFormatter.date(from: "2024-01-16")!
        let jan17 = CSVSchema.dateFormatter.date(from: "2024-01-17")!

        let income = Transaction(
            id: "ex-t1",
            type: .income,
            fromAmount: 0,
            toAmount: 3000,
            fromAccountId: "",
            toAccountId: checking.id,
            categoryId: salary.id,
            description: "Q1 bonus included",
            notes: "Monthly salary",
            date: jan15,
            tags: ["salary"]
        )

        let expense = Transaction(
            id: "ex-t2",
            type: .expense,
            fromAmount: 45.50,
            toAmount: 0,
            fromAccountId: checking.id,
            categoryId: groceries.id,
            notes: "Weekly groceries",
            date: jan16,
            tags: ["food", "essentials"]
        )

        let transfer = Transaction(
            id: "ex-t3",
            type: .transfer,
            fromAmount: 500,
            toAmount: 500,
            fromAccountId: checking.id,
            toAccountId: savings.id,
            notes: "Monthly savings",
            date: jan17
        )

        return CSVSerializer().serialize(
            transactions: [income, expense, transfer],
            accounts: [checking, savings],
            categories: [salary, food, groceries]
        )
    }()
}
