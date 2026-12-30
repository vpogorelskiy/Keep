import SwiftUI

extension View {
    @ViewBuilder
    public func optionalAccessibilityIdentifier(_ identifier: String?) -> some View {
        if let identifier {
            accessibilityIdentifier(identifier)
        } else {
            self
        }
    }
}

public extension View {
    /// Replaces VoiceOver's label only when `label` is set.
    @ViewBuilder
    func optionalAccessibilityLabel(_ label: String?) -> some View {
        if let label {
            // SkipUI takes the label as `Text` only.
            accessibilityLabel(Text(label))
        } else {
            self
        }
    }
}
