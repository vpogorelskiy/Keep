import Assets
import CoreUI
import FactoryKit
import SharedAccess
import SharedAccessApi
import SwiftUI

/// The Settings sheet until that screen is on Android: only the way to Shared Access.
struct SettingsPlaceholderScreen: View {
    // MARK: - UI Structure

    var body: some View {
        NavigationStack {
            ScrollView {
                NavigationLink {
                    Container.shared.sharedAccessViewsFactory().buildSharedAccessView()
                } label: {
                    FormRow(Strings.SharedAccess.title, icon: Icons.SharedAccess.sharedSpace)
                }
                .buttonStyle(.plain)
                .cardBackground(.raised)
                .padding(Spacing.md)
            }
            .background(AppColors.Background.sheet)
            .navigationTitle(Strings.Common.settings)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
