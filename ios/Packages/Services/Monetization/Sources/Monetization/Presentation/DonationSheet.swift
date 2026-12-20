import Analytics
import FactoryKit
import MonetizationApi
import SwiftUI

public extension View {
    /// Presents the donation sheet (Support Keep) as a sheet of its own. `source` says where it was opened
    /// from, for analytics. Over the Settings sheet this is a documented exception to "no sheet on a
    /// sheet" (navigation rules, ADR 0045).
    func donationSheet(
        isPresented: Binding<Bool>,
        source: AnalyticsDonationSource
    ) -> some View {
        modifier(DonationSheetModifier(isPresented: isPresented, source: source))
    }
}

private struct DonationSheetModifier: ViewModifier {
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
                DonationScreen(viewModel: DonationViewModel(
                    deps: DonationViewModelDepsImpl(donationService: donationService, analytics: analytics),
                    source: source
                ))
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
    @Injected(\.donationService)
    private var donationService: any DonationService
}

// MARK: - Private Methods

private extension DonationSheetModifier {
    func trackDismissal() {
        analytics.track(.sheetDismissed(screen: .donation))
    }
}

private struct DonationViewModelDepsImpl: DonationViewModelDeps {
    let donationService: any DonationService
    let analytics: any AnalyticsService
}
