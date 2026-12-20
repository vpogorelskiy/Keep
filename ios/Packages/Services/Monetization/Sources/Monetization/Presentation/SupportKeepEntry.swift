import FactoryKit
import MonetizationApi
import SwiftUI

/// Wraps an entry point to the donation sheet, such as a Support Keep row, and draws it only when the build
/// offers tips.
///
/// Availability is `DonationService.isAvailable`, off in Release 1.0 (ADR 0045). The entry is hidden, not
/// disabled.
public struct SupportKeepEntry<Content: View>: View {
    // MARK: - Constructors

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    // MARK: - UI Structure

    public var body: some View {
        if donationService.isAvailable {
            content
        }
    }

    // MARK: - Private Variables

    private let content: Content
    @Injected(\.donationService)
    private var donationService: any DonationService
}
