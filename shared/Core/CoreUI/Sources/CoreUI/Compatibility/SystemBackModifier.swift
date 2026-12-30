import SwiftUI

#if SKIP
import androidx.activity.compose.BackHandler

/// Runs `action` for Android's Back while the view is on screen, instead of leaving the screen.
struct SystemBackModifier: ContentModifier {
    let action: () -> Void

    // The generated memberwise bridge passes the closure as non-escaping.
    init(action: @escaping () -> Void) {
        self.action = action
    }

    func modify(view: any View) -> any View {
        ComposeView { context in
            BackHandler {
                action()
            }
            view.Compose(context: context)
        }
    }
}
#endif
