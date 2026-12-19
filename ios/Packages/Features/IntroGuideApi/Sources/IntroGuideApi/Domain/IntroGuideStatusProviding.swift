import Combine

/// Whether the first-launch intro still has steps to show. `AppRootView` covers the tabs with the intro
/// (`IntroGuideViewsFactory.makeIntroGuideView()`) while it's pending.
@MainActor
public protocol IntroGuideStatusProviding: AnyObject {
    /// `true` while at least one intro step hasn't been answered.
    var isPending: Bool { get }

    /// `isPending` now and after every change.
    var isPendingPublisher: AnyPublisher<Bool, Never> { get }
}
