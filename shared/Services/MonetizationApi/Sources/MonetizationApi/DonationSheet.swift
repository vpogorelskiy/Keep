import Analytics
import SwiftUI

public extension View {
    /// Presents the donation sheet (Support Keep) as a sheet of its own.
    ///
    /// Over the Settings sheet this is a documented exception to "no sheet on a sheet" (ADR 0045).
    ///
    /// - Parameter source: Where it was opened from, for analytics.
    func donationSheet(
        isPresented: Binding<Bool>,
        source: AnalyticsDonationSource
    ) -> some View {
        modifier(DonationSheetModifier(isPresented: isPresented, source: source))
    }
}

struct DonationSheetModifier: ViewModifier {
    // MARK: - Constructors

    init(
        isPresented: Binding<Bool>,
        source: AnalyticsDonationSource
    ) {
        _isPresented = isPresented
        self.source = source
    }

    // MARK: - Public Methods

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: trackDismissal) {
                donationViewsFactory.buildDonationView(source: source)
                    .presentationDetents([.large])
            }
            .onChange(of: isPresented) { _, isPresented in
                if isPresented { analytics.track(.donationOpened(source: source)) }
            }
    }

    // MARK: - Private Variables

    @Binding private var isPresented: Bool
    private let source: AnalyticsDonationSource
    @Environment(\.analyticsService)
    private var analytics: any AnalyticsService
    @Environment(\.donationViewsFactory)
    private var donationViewsFactory: any DonationViewsFactory
}

// MARK: - Private Methods

private extension DonationSheetModifier {
    func trackDismissal() {
        analytics.track(.sheetDismissed(screen: .donation))
    }
}
