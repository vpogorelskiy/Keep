import Automerge
@testable import AutomergeStore
import CoreDomain
import Foundation
import StorageApi
import XCTest

/// Measures what keeping the Automerge document costs: file size, load, a full save (what every
/// repository write paid before append mode), an append-mode save after one edit, a single-entity
/// diff write, a full read of transactions, accounts and categories (paid by a full rehydration) and
/// a read of a few changed entities (paid by an incremental one). The full transaction read is also
/// measured with the previous reader (`LegacyAutomergeEntityReader`) for comparison.
///
/// Skipped by default. Run with:
/// `TEST_RUNNER_RUN_BENCHMARKS=1 bundle exec fastlane test_package package:AutomergeStore configuration:Release`
final class DocumentCostBenchmarkTests: XCTestCase {
    let writer = AutomergeDiffWriter()
    let reader = AutomergeEntityReader()
    let legacyReader = LegacyAutomergeEntityReader()
    let clock = ContinuousClock()

    override func setUpWithError() throws {
        try super.setUpWithError()
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["RUN_BENCHMARKS"] == "1",
            "Set TEST_RUNNER_RUN_BENCHMARKS=1 to run document cost benchmarks"
        )
    }

    func testDocumentCost() throws {
        var rows = ["transactions | file KB | load ms | save ms | append save ms | 1 edit ms | read all ms | legacy read all ms | read 10 ms | accounts ms | categories ms | flat read ms | KB after 1k edits"]
        for count in Constants.transactionCounts {
            rows.append(try measureRow(transactionCount: count))
        }
        print("\n[DocumentCostBenchmark]\n" + rows.joined(separator: "\n") + "\n")
    }
}

// MARK: - Helpers

private extension DocumentCostBenchmarkTests {
    enum Constants {
        static let transactionCounts = [1_000, 5_000, 10_000]
        static let accountCount = 5
        static let categoryCount = 40
        static let topLevelCategoryCount = 12
        static let editCount = 1_000
        /// Entities in a typical incoming change, re-read by an incremental rehydration.
        static let changedCount = 10
        static let repetitions = 3
    }

    func measureRow(transactionCount: Int) throws -> String {
        let document = DocumentSchema.makeEmptyDocument()
        let transactions = makeTransactions(count: transactionCount)
        for transaction in transactions {
            try writer.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document)
        }
        try writeReferenceData(into: document)

        let data = try document.save()
        let loadTime = try median { _ = try Document(data) }
        let saveTime = try median { _ = try document.save() }

        let encoder = IncrementalDocumentEncoder(document: document, persistedData: nil)
        _ = encoder.contents()
        var appended = transactions[transactionCount / 3]
        let appendSaveTime = try median {
            appended.notes = UUID().uuidString
            try writer.write(appended, collection: DocumentCollection.transaction.rawValue, id: appended.id, into: document)
            _ = encoder.contents()
        }

        var edited = transactions[transactionCount / 2]
        let editTime = try median {
            edited.notes = UUID().uuidString
            try writer.write(edited, collection: DocumentCollection.transaction.rawValue, id: edited.id, into: document)
        }
        let readTime = try median {
            try expectAllRead(
                reader.read(Transaction.self, collection: DocumentCollection.transaction.rawValue, from: document),
                count: transactionCount
            )
        }
        let legacyReadTime = try median {
            try expectAllRead(
                legacyReader.read(Transaction.self, collection: DocumentCollection.transaction.rawValue, from: document),
                count: transactionCount
            )
        }
        let changedIds = transactions.prefix(Constants.changedCount).map(\.id)
        let changedReadTime = try median {
            try expectAllRead(
                reader.read(Transaction.self, collection: DocumentCollection.transaction.rawValue, ids: changedIds, from: document),
                count: Constants.changedCount
            )
        }
        let accountReadTime = try median {
            try expectAllRead(
                reader.read(Account.self, collection: DocumentCollection.account.rawValue, from: document),
                count: Constants.accountCount
            )
        }
        let categoryReadTime = try median {
            try expectAllRead(
                reader.read(SpendingCategory.self, collection: DocumentCollection.spendingCategory.rawValue, from: document),
                count: Constants.categoryCount
            )
        }
        let flatReadTime = try measureFlatRead(transactions)

        for index in 0..<Constants.editCount {
            var transaction = transactions[index % transactionCount]
            transaction.fromAmount += 1
            transaction.notes = "edit \(index)"
            try writer.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document)
        }
        let sizeAfterEdits = try document.save().count

        return [
            "\(transactionCount)",
            kilobytes(data.count),
            milliseconds(loadTime),
            milliseconds(saveTime),
            milliseconds(appendSaveTime),
            milliseconds(editTime),
            milliseconds(readTime),
            milliseconds(legacyReadTime),
            milliseconds(changedReadTime),
            milliseconds(accountReadTime),
            milliseconds(categoryReadTime),
            milliseconds(flatReadTime),
            kilobytes(sizeAfterEdits)
        ].joined(separator: " | ")
    }

    /// Baseline: the same transactions encoded in their plain Codable layout and decoded in place,
    /// as the store did before field groups, tag sets and derived fields.
    func measureFlatRead(_ transactions: [Transaction]) throws -> Duration {
        let document = DocumentSchema.makeEmptyDocument()
        let encoder = AutomergeEncoder(doc: document)
        for transaction in transactions {
            try encoder.encode(transaction, at: [AnyCodingKey(DocumentCollection.transaction.rawValue), AnyCodingKey(transaction.id)])
        }
        let decoder = AutomergeDecoder(doc: document)
        return try median {
            for transaction in transactions {
                _ = try decoder.decode(
                    Transaction.self,
                    from: [AnyCodingKey(DocumentCollection.transaction.rawValue), AnyCodingKey(transaction.id)]
                )
            }
        }
    }

    /// Throws unless every entity was read, so a failing read can't pass as a fast one.
    func expectAllRead<T>(_ results: [(id: String, result: Result<T, Error>)], count: Int) throws {
        for (_, result) in results {
            _ = try result.get()
        }
        guard results.count == count else {
            throw IncompleteRead(expected: count, actual: results.count)
        }
    }

    func median(_ operation: () throws -> Void) rethrows -> Duration {
        var durations: [Duration] = []
        for _ in 0..<Constants.repetitions {
            durations.append(try clock.measure(operation))
        }
        return durations.sorted()[Constants.repetitions / 2]
    }

    func makeTransactions(count: Int) -> [Transaction] {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        return (0..<count).map { index in
            Transaction(
                type: .expense,
                fromAmount: Amount(Decimal(index % 500)) + 0.99,
                fromAccountId: "account-\(index % Constants.accountCount)",
                categoryId: "category-\(index % Constants.categoryCount)",
                description: "Merchant \(index % 300)",
                notes: index.isMultiple(of: 4) ? "Note for transaction \(index)" : nil,
                date: start.addingTimeInterval(Double(index) * 3_600),
                tags: index.isMultiple(of: 10) ? ["tag\(index % 7)"] : [],
                createdAt: start,
                updatedAt: start
            )
        }
    }

    func writeReferenceData(into document: Document) throws {
        for index in 0..<Constants.accountCount {
            let account = Account(id: "account-\(index)", name: "Account \(index)", type: .cash, currencyCode: "USD")
            try writer.write(account, collection: DocumentCollection.account.rawValue, id: account.id, into: document)
        }
        for index in 0..<Constants.categoryCount {
            let category = SpendingCategory(
                id: "category-\(index)",
                name: "Category \(index)",
                parentCategoryId: index < Constants.topLevelCategoryCount ? nil : "category-\(index % Constants.topLevelCategoryCount)",
                type: .expense
            )
            try writer.write(category, collection: DocumentCollection.spendingCategory.rawValue, id: category.id, into: document)
        }
    }

    func milliseconds(_ duration: Duration) -> String {
        let (seconds, attoseconds) = duration.components
        return String(format: "%.1f", Double(seconds) * 1_000 + Double(attoseconds) / 1e15)
    }

    func kilobytes(_ bytes: Int) -> String {
        String(bytes / 1_024)
    }
}

/// A benchmark read returned fewer entities than it wrote.
private struct IncompleteRead: Error {
    let expected: Int
    let actual: Int
}
