import CoreUtilities
import Foundation
import SwiftUI

extension OpenURLAction {
    /// Opens a link in another app, and logs when none takes it.
    ///
    /// SkipUI's own action crashes then: its Compose handler throws, which the call from native Swift can't catch.
    @MainActor static let android = OpenURLAction { url in
        guard let failure = LinkOpener().open(url.absoluteString) else { return .handled }
        CoreUtilities.Logger.shared.error("[OpenURLAction] no app opened a \(url.scheme ?? "") link: \(failure)")
        return .discarded
    }
}
