#if canImport(SkipFuse)
import SkipFuse
#endif
import SwiftUI

extension View {
    /// Gives the items of the Material navigation bar their names for TalkBack.
    ///
    /// The bar draws icons only, and SkipUI drops an `accessibilityLabel` set in `tabItem`.
    /// - Parameter labels: One name per tab, in bar order. `nil` hides the item: it has its own control on top.
    func tabBarAccessibility(labels: [String?]) -> some View {
        #if os(Android)
        return composeModifier { TabBarAccessibilityModifier(labels: labels.map { $0 ?? "" }) }
        #else
        return self
        #endif
    }
}

#if SKIP
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics

struct TabBarAccessibilityModifier: ContentModifier {
    let labels: [String]

    func modify(view: any View) -> any View {
        view.material3NavigationBar { options in
            options.copy(itemModifier: { index in
                let label = labels[index]
                return label.isEmpty ? Modifier.clearAndSetSemantics {} : Modifier.semantics { contentDescription = label }
            })
        }
    }
}
#endif
