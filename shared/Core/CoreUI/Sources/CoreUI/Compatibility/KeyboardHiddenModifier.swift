import SwiftUI

#if SKIP
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.ui.platform.LocalDensity

/// Leaves the view out while the system keyboard is up.
struct KeyboardHiddenModifier: ContentModifier {
    func modify(view: any View) -> any View {
        ComposeView { context in
            if WindowInsets.ime.getBottom(LocalDensity.current) == 0 {
                view.Compose(context: context)
            }
        }
    }
}
#endif
