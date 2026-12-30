import Foundation

/// Writes an example CSV file to import transactions from, and returns its URL.
public protocol ExportExampleCSVUseCase {
    func execute() async throws -> URL
}
