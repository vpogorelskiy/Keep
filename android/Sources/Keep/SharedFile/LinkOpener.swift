#if SKIP
import android.content.Intent
import Foundation
import SwiftUI

/// Opens an address in the app that takes it, called from native Swift by the app's `openURL`.
public final class LinkOpener: @unchecked Sendable {
    public init() {}

    /// Returns why nothing opened, or nil when another app did.
    public func open(_ address: String) -> String? {
        guard let activity = UIApplication.shared.androidActivity else { return "The app has no activity" }
        do {
            activity.startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(address)))
            return nil
        } catch {
            return (error as? ErrorException)?.cause?.toString() ?? "\(error)"
        }
    }
}
#endif
