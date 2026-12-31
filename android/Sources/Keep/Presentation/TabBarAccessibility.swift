#if canImport(SkipFuse)
import SkipFuse
#endif
import SwiftUI

extension View {
    /// Sizes and colors the Material navigation bar for icons without labels and names its items for TalkBack.
    ///
    /// The bar draws icons only, and SkipUI drops an `accessibilityLabel` set in `tabItem`.
    /// - Parameters:
    ///   - labels: One name per tab, in bar order. `nil` hides the item: it has its own control on top.
    ///   - identifiers: One identifier per tab, in the same order, for the end-to-end tests.
    func tabBarAccessibility(
        labels: [String?],
        identifiers: [String?]
    ) -> some View {
        #if os(Android)
        return composeModifier {
            TabBarAccessibilityModifier(labels: labels.map { $0 ?? "" }, identifiers: identifiers.map { $0 ?? "" })
        }
        #else
        return self
        #endif
    }
}

#if SKIP
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTagsAsResourceId
import androidx.compose.ui.unit.dp

struct TabBarAccessibilityModifier: ContentModifier {
    let labels: [String]
    let identifiers: [String]

    // SKIP INSERT: @OptIn(androidx.compose.ui.ExperimentalComposeUiApi::class)
    func modify(view: any View) -> any View {
        view.material3NavigationBar { options in
            // The bar draws behind the system's gesture area, which its own height includes.
            let barColor = MaterialTheme.colorScheme.surfaceContainer
            let itemColors = NavigationBarItemDefaults.colors(indicatorColor: MaterialTheme.colorScheme.secondaryContainer)
            let gestureArea = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
            return options.copy(modifier: options.modifier.height(64.dp + gestureArea), containerColor: barColor, itemModifier: { index in
                let label = labels[index]
                if label.isEmpty {
                    return Modifier.clearAndSetSemantics {}
                }
                return Modifier.semantics {
                    contentDescription = label
                    testTagsAsResourceId = true
                }.testTag(identifiers[index])
            }, itemColors: itemColors)
        }
    }
}
#endif
