import Foundation

/// Whether the first-launch intro still has steps to show. While it's pending, the app's root view shows the
/// intro (`IntroGuideViewsFactory.makeIntroGuideView()`) over the tabs, or on Android in their place.
@MainActor
public protocol IntroGuideStatusProviding: AnyObject {
    /// `true` while at least one intro step hasn't been answered.
    var isPending: Bool { get }
}
