import SwiftUI

extension NavigationPath {
    /// Pops the top screen if there is one: a second tap while a picker closes must not pop an empty path.
    mutating func removeLastIfPresent() {
        guard !isEmpty else { return }
        removeLast()
    }
}
