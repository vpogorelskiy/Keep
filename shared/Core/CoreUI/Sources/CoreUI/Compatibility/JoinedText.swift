import SwiftUI

/// Two texts in one line, each with its own style, as `Text + Text`.
///
/// SkipUI can't add texts. On Android they stand next to each other, and the second one wraps in its own column.
public struct JoinedText: View {
    // MARK: - Constructors

    public init(
        _ first: Text,
        _ second: Text
    ) {
        self.first = first
        self.second = second
    }

    // MARK: - UI Structure

    public var body: some View {
        #if os(Android)
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            first
            second
        }
        #else
        first + second
        #endif
    }

    // MARK: - Private Variables

    private let first: Text
    private let second: Text
}
