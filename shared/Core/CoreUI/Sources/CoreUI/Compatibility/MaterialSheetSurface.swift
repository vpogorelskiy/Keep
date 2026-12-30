import SwiftUI

#if SKIP
import androidx.compose.material3.MaterialTheme

/// Makes Material's `surface` the sheet color for the content of a sheet.
///
/// SkipUI paints every navigation stack with `surface`, the color of a full screen, which is darker than a sheet in
/// dark mode.
struct MaterialSheetSurface: ContentModifier {
    func modify(view: any View) -> any View {
        ComposeView { context in
            let colors = MaterialTheme.colorScheme
            MaterialTheme(colorScheme: colors.copy(surface: colors.surfaceContainerLow)) {
                view.Compose(context: context)
            }
        }
    }
}
#endif
