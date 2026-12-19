import Foundation

public extension String {
    /// Collapses all runs of whitespace/newlines into single spaces and trims the ends.
    ///
    /// Entity names (accounts, categories) must pass through this before being stored.
    var normalizedEntityName: String {
        components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
