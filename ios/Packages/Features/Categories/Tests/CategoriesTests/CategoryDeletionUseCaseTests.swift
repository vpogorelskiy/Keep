import CategoriesApi
import Combine
import CoreDomain
import XCTest
@testable import Categories

@MainActor
final class CategoryDeletionUseCaseTests: XCTestCase {
    private let root = SpendingCategory(id: "root", name: "Housing")
    private let child = SpendingCategory(id: "child", name: "Rent", parentCategoryId: "root")
    private let target = SpendingCategory(id: "target", name: "Other")

    func testPreviewCountsDescendantsAndTransactionsAndDefaultsToParent() async throws {
        let categories = MockCategoryRepository()
        categories.categories = [root, child, target, SpendingCategory(id: "income", name: "Salary", type: .income)]
        let transactions = DeletionTransactionRepository()
        transactions.items = [transaction(id: "a", categoryId: "root"), transaction(id: "b", categoryId: "child")]
        let useCase = makeUseCase(categories: categories, transactions: transactions)
        let preview = try await useCase.preview(id: "root")
        XCTAssertEqual(preview.subcategoryCount, 1)
        XCTAssertEqual(preview.transactionCount, 2)
        XCTAssertEqual(preview.destinations.map(\.id), ["target"])
        let childPreview = try await useCase.preview(id: "child")
        XCTAssertEqual(childPreview.defaultDestinationId, "root")
    }

    func testDeleteMovesEveryDescendantsTransactionsAndUndoPreservesCurrentEdits() async throws {
        let categories = MockCategoryRepository()
        categories.categories = [root, child, target]
        let transactions = DeletionTransactionRepository()
        transactions.items = [transaction(id: "a", categoryId: "root"), transaction(id: "b", categoryId: "child")]
        let useCase = makeUseCase(categories: categories, transactions: transactions)
        let snapshot = try await useCase.execute(id: "root", destinationId: "target")
        XCTAssertEqual(categories.categories.map(\.id), ["target"])
        XCTAssertEqual(transactions.items.compactMap(\.categoryId), ["target", "target"])
        transactions.items[0].notes = "Edited while toast visible"
        transactions.items[1].categoryId = nil // User changed the category after deletion.
        try await useCase.undo(snapshot)
        XCTAssertEqual(Set(categories.categories.map(\.id)), ["root", "child", "target"])
        XCTAssertEqual(transactions.items[0].categoryId, "root")
        XCTAssertEqual(transactions.items[0].notes, "Edited while toast visible")
        XCTAssertNil(transactions.items[1].categoryId)
    }

    func testLeaveUncategorizedUndoDoesNotResurrectDeletedTransactions() async throws {
        let categories = MockCategoryRepository()
        categories.categories = [root, child]
        let transactions = DeletionTransactionRepository()
        transactions.items = [transaction(id: "a", categoryId: "root"), transaction(id: "b", categoryId: "child")]
        let useCase = makeUseCase(categories: categories, transactions: transactions)
        let snapshot = try await useCase.execute(id: "root", destinationId: nil)
        XCTAssertTrue(transactions.items.allSatisfy { $0.categoryId == nil })
        transactions.items.removeAll { $0.id == "b" }
        try await useCase.undo(snapshot)
        XCTAssertEqual(transactions.items.count, 1)
        XCTAssertEqual(transactions.items.first?.categoryId, "root")
    }

    func testFailedCategoryDeleteCompensatesPartialDeletionAndTransactionMove() async throws {
        let categories = PartiallyFailingCategoryRepository()
        categories.categories = [root, child, target]
        let transactions = DeletionTransactionRepository()
        transactions.items = [transaction(id: "a", categoryId: "child")]
        let useCase = makeUseCase(categories: categories, transactions: transactions)
        do {
            _ = try await useCase.execute(id: "root", destinationId: "target")
            XCTFail("Expected deletion failure")
        } catch {}
        XCTAssertEqual(Set(categories.categories.map(\.id)), ["root", "child", "target"])
        XCTAssertEqual(transactions.items.first?.categoryId, "child")
    }

    func testUndoUpdatesOnlyCategoryLinkAtWriteTime() async throws {
        let categories = MockCategoryRepository()
        categories.categories = [root, target]
        let transactions = DeletionTransactionRepository()
        transactions.items = [transaction(id: "a", categoryId: "root")]
        let useCase = makeUseCase(categories: categories, transactions: transactions)
        let snapshot = try await useCase.execute(id: "root", destinationId: "target")
        transactions.beforeBatch = { transactions.items[0].notes = "Concurrent edit" }
        try await useCase.undo(snapshot)
        XCTAssertEqual(transactions.items[0].categoryId, "root")
        XCTAssertEqual(transactions.items[0].notes, "Concurrent edit")
    }

    func testDeletionIncludesTransactionsBeyondDefaultRepositoryFetchLimit() async throws {
        let categories = MockCategoryRepository()
        categories.categories = [root, target]
        let transactions = DeletionTransactionRepository()
        transactions.items = (0..<501).map { transaction(id: "tx-\($0)", categoryId: "root") }
        let useCase = makeUseCase(categories: categories, transactions: transactions)
        let preview = try await useCase.preview(id: "root")
        XCTAssertEqual(preview.transactionCount, 501)
        _ = try await useCase.execute(id: "root", destinationId: "target")
        XCTAssertTrue(transactions.items.allSatisfy { $0.categoryId == "target" })
    }

    func testTransactionLinkedDuringMoveCancelsDeletionAndRestoresLinks() async throws {
        let categories = MockCategoryRepository()
        categories.categories = [root, target]
        let transactions = DeletionTransactionRepository()
        transactions.items = [transaction(id: "a", categoryId: "root")]
        let useCase = makeUseCase(categories: categories, transactions: transactions)
        let linkedMeanwhile = transaction(id: "b", categoryId: "root")
        transactions.beforeBatch = {
            transactions.beforeBatch = nil
            transactions.items.append(linkedMeanwhile)
        }
        do {
            _ = try await useCase.execute(id: "root", destinationId: "target")
            XCTFail("Expected the deletion to be cancelled")
        } catch {
            XCTAssertEqual(
                CategoryDeletionFailure.userMessage(for: error, fallback: ""),
                CategoryDeletionFailure.transactionsChanged.userMessage
            )
        }
        XCTAssertEqual(Set(categories.categories.map(\.id)), ["root", "target"])
        XCTAssertEqual(transactions.items.map(\.categoryId), ["root", "root"])
    }

    func testInvalidDestinationDoesNotMutateAnything() async throws {
        let categories = MockCategoryRepository()
        categories.categories = [root, child]
        let transactions = DeletionTransactionRepository()
        transactions.items = [transaction(id: "a", categoryId: "root")]
        let useCase = makeUseCase(categories: categories, transactions: transactions)
        do {
            _ = try await useCase.execute(id: "root", destinationId: "child")
            XCTFail("Expected invalid destination")
        } catch {}
        XCTAssertEqual(categories.categories.count, 2)
        XCTAssertEqual(transactions.items.first?.categoryId, "root")
    }

    func testDeleteRemovesBudgetLinesOfTheSubtreeAndUndoRestoresThem() async throws {
        let categories = MockCategoryRepository()
        categories.categories = [root, child, target]
        let budget = DeletionBudgetLineRepository()
        budget.lines = [
            BudgetLine.category("child", amount: 100, currencyCode: "USD"),
            BudgetLine.category("target", amount: 50, currencyCode: "USD"),
            BudgetLine.other(amount: 10, currencyCode: "USD")
        ]
        let useCase = makeUseCase(categories: categories, transactions: DeletionTransactionRepository(), budget: budget)
        let snapshot = try await useCase.execute(id: "root", destinationId: "target")
        XCTAssertEqual(Set(budget.lines.map(\.id)), ["target", BudgetLine.otherId])
        XCTAssertEqual(snapshot.budgetLines.map(\.id), ["child"])
        try await useCase.undo(snapshot)
        XCTAssertEqual(Set(budget.lines.map(\.id)), ["child", "target", BudgetLine.otherId])
    }

    func testFailedCategoryDeleteRestoresTheSubtreesBudgetLines() async throws {
        let categories = PartiallyFailingCategoryRepository()
        categories.categories = [root, child, target]
        let budget = DeletionBudgetLineRepository()
        let childLine = BudgetLine.category("child", amount: 100, currencyCode: "USD")
        budget.lines = [childLine, BudgetLine.other(amount: 10, currencyCode: "USD")]
        let useCase = makeUseCase(categories: categories, transactions: DeletionTransactionRepository(), budget: budget)
        do {
            _ = try await useCase.execute(id: "root", destinationId: "target")
            XCTFail("Expected deletion failure")
        } catch {
            XCTAssertEqual((error as NSError).domain, "delete")
        }
        XCTAssertEqual(budget.lines.first { $0.id == "child" }, childLine)
        XCTAssertEqual(budget.lines.count, 2)
    }
}

// MARK: - Private Methods

private extension CategoryDeletionUseCaseTests {
    func makeUseCase(
        categories: CategoryRepository,
        transactions: TransactionRepository,
        budget: BudgetLineRepository = DeletionBudgetLineRepository()
    ) -> CategoryDeletionUseCaseImpl {
        CategoryDeletionUseCaseImpl(
            deps: TestDeletionDeps(categoryRepository: categories, transactionRepository: transactions, budgetLineRepository: budget)
        )
    }

    func transaction(id: String, categoryId: String) -> Transaction {
        Transaction(id: id, type: .expense, fromAmount: 10, fromAccountId: "account", categoryId: categoryId)
    }
}

private struct TestDeletionDeps: CategoryDeletionUseCaseImplDeps {
    let categoryRepository: CategoryRepository
    let transactionRepository: TransactionRepository
    let budgetLineRepository: BudgetLineRepository
}

private final class DeletionBudgetLineRepository: BudgetLineRepository {
    var lines: [BudgetLine] = []
    var budgetLinesPublisher: AnyPublisher<[BudgetLine], Never> { Just(lines).eraseToAnyPublisher() }
    func getBudgetLines() async throws -> [BudgetLine] { lines }
    func saveBudgetLines(_ upserts: [BudgetLine], deletingIds deletedIds: [String]) async throws {
        lines.removeAll { line in deletedIds.contains(line.id) || upserts.contains { $0.id == line.id } }
        lines += upserts
    }
    func deleteAllBudgetLines() async throws { lines = [] }
}

private final class PartiallyFailingCategoryRepository: MockCategoryRepository {
    override func deleteCategory(id: String) async throws {
        try await super.deleteCategory(id: id)
        throw NSError(domain: "delete", code: 1)
    }
}

private final class DeletionTransactionRepository: TransactionRepository {
    var items: [Transaction] = []
    var beforeBatch: (() -> Void)?
    var transactionsPublisher: AnyPublisher<[Transaction], Never> { Just(items).eraseToAnyPublisher() }
    func getTransactions() async throws -> [Transaction] { Array(items.prefix(500)) }
    func getTransactions(from: Date, to: Date) async throws -> [Transaction] { items }
    func getTransactions(accountId: String) async throws -> [Transaction] { items }
    func getTransactions(categoryId: String) async throws -> [Transaction] { items.filter { $0.categoryId == categoryId } }
    func getTransactions(predicates: [TransactionPredicate]) async throws -> [Transaction] { items.filter { item in predicates.allSatisfy { $0.matches(item) } } }
    func countTransactions() async throws -> Int { items.count }
    func getTransaction(id: String) async throws -> Transaction? { items.first { $0.id == id } }
    func getTransactions(ids: [String]) async throws -> [Transaction] { items.filter { ids.contains($0.id) } }
    func searchTransactions(query: String) async throws -> [Transaction] { items }
    func createTransaction(_ transaction: Transaction) async throws { items.append(transaction) }
    func updateTransaction(_ transaction: Transaction) async throws {
        if let index = items.firstIndex(where: { $0.id == transaction.id }) { items[index] = transaction }
    }
    func deleteTransaction(id: String) async throws { items.removeAll { $0.id == id } }
    func performBatch(_ operations: [TransactionBatchOperation], onProgress: (@Sendable (Int, Int) -> Void)?) async throws {
        beforeBatch?()
        for operation in operations {
            switch operation {
            case .create(let transaction): try await createTransaction(transaction)
            case .update(let transaction): try await updateTransaction(transaction)
            case .reassignCategory(let id, let expected, let replacement):
                if let index = items.firstIndex(where: { $0.id == id && $0.categoryId == expected }) {
                    items[index].categoryId = replacement
                }
            case .delete(let id): try await deleteTransaction(id: id)
            }
        }
    }
}
