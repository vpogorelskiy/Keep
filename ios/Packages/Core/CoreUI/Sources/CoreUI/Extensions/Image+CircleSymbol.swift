import SwiftUI

public extension Image {
    /// Colors a symbol on a filled circle (check, minus, x): the circle in `fill`, the symbol in `foreground`.
    ///
    /// The glyphs have one color, with the symbol cut out of the circle, so palette and multicolor rendering don't
    /// work on them. A smaller circle behind the glyph shows through the cut-out.
    func circleSymbolStyle(
        _ foreground: Color,
        on fill: Color
    ) -> some View {
        foregroundStyle(fill)
            .background { Circle().fill(foreground).padding(4) }
    }
}
