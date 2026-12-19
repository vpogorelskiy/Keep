import Foundation

/// One screen of the first-launch intro, in the order they're shown. A step is pending until the user
/// has answered it; answered steps never show again.
enum IntroGuideStep: CaseIterable, Equatable {
    /// "Share usage statistics": Share / Not now (ADR 0050).
    case analyticsConsent
}
