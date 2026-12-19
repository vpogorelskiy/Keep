import Foundation

/// A tag and how many non-draft transactions use it. A split counts once: every part carries the
/// split's tags, so its parts count as one use. A tag created on this device that nothing uses yet has 0.
public struct TagUsage: Sendable, Hashable {
    // MARK: - Public Variables

    public let name: String
    public let count: Int

    // MARK: - Constructors

    public init(
        name: String,
        count: Int
    ) {
        self.name = name
        self.count = count
    }
}
