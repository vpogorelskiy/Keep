import Analytics
import Assets
import CoreUI
import RecurringApi
import SwiftUI

/// The Repeat sheet over Add, Edit and Copy transaction (Penpot "Recurring Transactions"): full
/// height, ✕ / ✓, title "Repeat", and `RepeatSettingsSection` on a working copy. ✕ or a swipe down
/// keeps the form's previous settings; ✓ hands the copy (nil for Never) to `onApply` and closes.
struct RepeatSheet: View {
    // MARK: - Constructors

    init(
        viewModel: RepeatSettingsViewModel,
        onApply: @escaping (RepeatSettings?) -> Void
    ) {
        self.viewModel = viewModel
        self.onApply = onApply
    }

    // MARK: - UI Structure

    var body: some View {
        NavigationStack {
            ScrollView {
                RepeatSettingsSection(viewModel: viewModel)
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.sm)
            }
            .background(AppColors.Background.sheet)
            .navigationTitle(Strings.Common.repeatTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarWithoutSystemGlass {
                ToolbarItem(placement: .cancellationAction) {
                    GlassIconButton(
                        systemName: Icons.DesignSystem.close,
                        accessibilityLabel: Strings.Common.close
                    ) {
                        analytics.track(.closeTapped(screen: .repeatSettings))
                        dismiss()
                    }
                    .accessibilityIdentifier(UITestIdentifiers.Repeat.closeButton)
                }
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmButton(accessibilityLabel: Strings.Common.done) {
                        onApply(viewModel.settings)
                        dismiss()
                    }
                    .accessibilityIdentifier(UITestIdentifiers.Repeat.confirmButton)
                }
            }
        }
        .presentationDetents([.large])
        .trackScreen(.repeatSettings)
    }

    // MARK: - Private Variables

    @ObservedObject private var viewModel: RepeatSettingsViewModel

    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.analyticsService)
    private var analytics
    private let onApply: (RepeatSettings?) -> Void
}
