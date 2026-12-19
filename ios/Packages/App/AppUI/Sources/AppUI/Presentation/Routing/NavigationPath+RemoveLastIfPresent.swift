import SwiftUI

extension NavigationPath {
    // MARK: - Public Methods

    /// Pops the top screen if there is one. Pickers pop on selection, and a fast double tap can
    /// select twice before the first pop lands; `removeLast()` on an empty path traps.
    mutating func removeLastIfPresent() {
        guard !isEmpty else { return }
        removeLast()
    }
}
