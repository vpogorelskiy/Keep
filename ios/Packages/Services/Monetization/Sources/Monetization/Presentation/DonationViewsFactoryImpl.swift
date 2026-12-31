import Analytics
import MonetizationApi
import SwiftUI

final class DonationViewsFactoryImpl {
    typealias Deps = DonationViewModelDeps

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Private Variables

    private let deps: Deps
}

// MARK: - DonationViewsFactory

extension DonationViewsFactoryImpl: DonationViewsFactory {
    func buildDonationView(source: AnalyticsDonationSource) -> AnyView {
        AnyView(DonationScreen(viewModel: DonationViewModel(deps: self.deps, source: source)))
    }
}
