import SwiftUI

public extension Image {
    /// A custom symbol from the Assets bundle's `Symbols.xcassets`. It scales with fonts and weights
    /// like an SF Symbol.
    init(customSymbol name: String) {
        self.init(name, bundle: AssetsBundle.bundle)
    }
}
