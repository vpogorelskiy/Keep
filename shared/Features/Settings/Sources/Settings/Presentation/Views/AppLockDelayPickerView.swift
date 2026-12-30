import Analytics
import AppLockApi
import Assets
import CoreUI
import SwiftUI

/// Settings › Privacy › Require (Penpot "Require Picker"): how long the app may stay in the
/// background before App lock asks again. Pushed inside the Settings sheet.
struct AppLockDelayPickerView: View {
    // MARK: - Constructors

    init(
        selected: AppLockDelay,
        onSelect: @escaping (AppLockDelay) -> Void
    ) {
        self.selected = selected
        self.onSelect = onSelect
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                VStack(spacing: 0) {
                    ForEach(AppLockDelay.allCases) { delay in
                        optionRow(delay, isLast: delay == AppLockDelay.allCases.last)
                    }
                }
                .cardBackground(.raised)
                Text(Strings.Settings.appLockDelayFootnote)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .padding(.horizontal, Spacing.md)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .background(AppColors.Background.sheet)
        .accessibilityIdentifier(UITestIdentifiers.Settings.appLockDelayPicker)
        .navigationTitle(Strings.Settings.appLockRequire)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen(.appLockDelay)
    }

    // MARK: - Private Variables

    private let selected: AppLockDelay
    private let onSelect: (AppLockDelay) -> Void
}

// MARK: - Private Methods

private extension AppLockDelayPickerView {
    func optionRow(_ delay: AppLockDelay, isLast: Bool) -> some View {
        Button {
            onSelect(delay)
        } label: {
            FormRow(
                AppLockDelay.title(delay),
                accessory: delay == selected ? .checkmark : .none,
                showsSeparator: !isLast
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.Settings.appLockDelayOption(delay.id))
        .accessibilityAddTraits(delay == selected ? .isSelected : [])
    }
}

extension AppLockDelay {
    /// The option's label, also the value of the Require row.
    static func title(_ delay: AppLockDelay) -> String {
        switch delay {
        case .immediately: Strings.Settings.appLockDelayImmediately
        case .oneMinute: Strings.Settings.appLockDelayOneMinute
        case .fiveMinutes: Strings.Settings.appLockDelayFiveMinutes
        }
    }
}
