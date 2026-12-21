import Foundation
import SwiftUI

/// View model for selection row component.
@MainActor
public class SelectionRowViewModel {
    /// What a selection row shows: a placeholder, or the picked item.
    public enum State {
        case empty(placeholder: String)
        case loaded(icon: String?, title: String, colorHex: String?)
        
        public var title: String {
            switch self {
            case .empty(let placeholder):
                placeholder
            case .loaded(_, let title, _):
                title
            }
        }
        
        public var icon: String? {
            switch self {
            case .empty:
                nil
            case .loaded(let icon, _, _):
                icon
            }
        }

        public var isLoaded: Bool {
            if case .loaded = self { return true }
            return false
        }
    }

    // MARK: - Public Variables

    /// The current state of the selection row.
    public var state: State

    /// Whether to show a clear button when item is selected.
    public let showClearButton: Bool
    public let showChevron: Bool

    /// Action to perform when clear button is tapped.
    public var onClear: (() -> Void)?

    // MARK: - Constructors

    public init(
        state: State,
        showClearButton: Bool = false,
        showChevron: Bool = false,
        onClear: (() -> Void)? = nil
    ) {
        self.state = state
        self.showClearButton = showClearButton
        self.showChevron = showChevron
        self.onClear = onClear
    }
}

#if !os(Android)
// MARK: - ObservableObject

extension SelectionRowViewModel: ObservableObject {}
#endif
