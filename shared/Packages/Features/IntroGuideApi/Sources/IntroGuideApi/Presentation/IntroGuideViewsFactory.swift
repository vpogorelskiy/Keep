import SwiftUI

/// Builds the first-launch intro: a full-screen sequence of guidance steps, the first being the
/// "Share usage statistics" question. The intro goes away by itself once every step is answered.
@MainActor
public protocol IntroGuideViewsFactory {
    func makeIntroGuideView() -> AnyView
}
