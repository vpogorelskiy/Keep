import Foundation

public extension Collection {
    /// Safe subscript access.
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }

    /// Checks if collection is not empty.
    var isNotEmpty: Bool {
        !isEmpty
    }
}

public extension Array {
    /// Removes element at index safely.
    @discardableResult
    mutating func remove(at index: Index) -> Element? {
        guard indices.contains(index) else { return nil }
        return remove(at: index)
    }

    /// Chunked into arrays of size.
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}

public extension Sequence where Element: Hashable {
    /// Removes duplicates while preserving order.
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
