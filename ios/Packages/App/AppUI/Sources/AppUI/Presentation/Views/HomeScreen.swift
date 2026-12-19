import Analytics
import Assets
import CoreUI
import SwiftUI

/// The Home tab (ADR 0048; Penpot "Home"): Favorites, This month and Balance in a fixed
/// order. Layout only: each section is a feature's view with its own view model, so the favorites show
/// and take taps while the cards below still load, and each card appears once its data is in.
struct HomeScreen<Favorites: View, Month: View, Balance: View>: View {
    // MARK: - Constructors

    init(
        favorites: Favorites,
        month: Month,
        balance: Balance
    ) {
        self.favorites = favorites
        self.month = month
        self.balance = balance
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            // No spacing here: a hidden section takes no room, and visible ones add their own top gap.
            VStack(alignment: .leading, spacing: 0) {
                favorites
                month
                balance
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Spacing.xl)
        }
        .background(AppColors.Background.grouped)
        .navigationTitle(Strings.AppUI.homeTitle)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Home.screen)
        .trackScreen(.home)
    }

    // MARK: - Private Variables

    private let favorites: Favorites
    private let month: Month
    private let balance: Balance
}
