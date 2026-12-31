import Analytics
import SwiftUI

/// Builds the screens where a donation is made.
@MainActor
public protocol DonationViewsFactory {
    /// Returns the donation screen (Support Keep), which `.donationSheet` presents.
    ///
    /// - Parameter source: Where the sheet was opened from, for analytics.
    func buildDonationView(source: AnalyticsDonationSource) -> AnyView
}
