#if canImport(SkipFuse)
import SkipFuse
#endif
import SwiftUI

extension View {
    /// Centres the `navigationTitle` of every screen below, sheets included; Material's default is a leading title.
    ///
    /// A title drawn in a `.principal` toolbar item needs CoreUI's `centeredInTopBar()` as well.
    func centeredTopBarTitles() -> some View {
        #if os(Android)
        return composeModifier { CenteredTopBarTitlesModifier() }
        #else
        return self
        #endif
    }
}

#if SKIP
struct CenteredTopBarTitlesModifier: ContentModifier {
    func modify(view: any View) -> any View {
        view.material3TopAppBar { options in
            options.copy(preferCenterAlignedStyle: true)
        }
    }
}
#endif
