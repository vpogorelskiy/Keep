import Assets
import CoreUI
import CoreUtilities
import SwiftUI

/// A settings screen that lets the user choose the app UI language.
///
/// Selecting any row writes the chosen locale to `UserDefaults["AppleLanguages"]` and
/// displays a "restart required" confirmation (Option A flow).
struct UILanguagePickerView: View {

    // MARK: - Init

    /// - Parameters:
    ///   - selectedIdentifier: The currently stored BCP-47 identifier, or `nil` for device language.
    ///   - onSelect: Called with the chosen `AppLanguage` (including ``AppLanguage/system``).
    init(
        selectedIdentifier: String?,
        onSelect: @escaping (AppLanguage) -> Void
    ) {
        self.selectedIdentifier = selectedIdentifier
        self.onSelect = onSelect
    }

    // MARK: - Body

    var body: some View {
        List {
            Section {
                languageRow(AppLanguage.system)
                    .systemListRowBackground()
            }

            Section {
                ForEach(AppLanguage.available) { language in
                    languageRow(language)
                        .systemListRowBackground()
                }
            }
        }
        .systemListBackground()
        .sectionSpacing(Spacing.betweenSections)
        .navigationTitle(Strings.Settings.uiLanguagePickerTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Private

    private let selectedIdentifier: String?
    private let onSelect: (AppLanguage) -> Void

    private var isSystemSelected: Bool {
        selectedIdentifier == nil || selectedIdentifier?.isEmpty == true
    }

    @ViewBuilder
    private func languageRow(_ language: AppLanguage) -> some View {
        let isSelected = language.id == AppLanguage.system.id
            ? isSystemSelected
            : selectedIdentifier == language.id

        Button {
            onSelect(language)
        } label: {
            HStack(spacing: Spacing.md) {
                VStack(alignment: .leading, spacing: 2) {
                    if language.id == AppLanguage.system.id {
                        Text(Strings.Settings.uiLanguageSystemDefault)
                            .font(AppFonts.body)
                            .foregroundColor(AppColors.Text.primary)
                        if let deviceName = Locale.current.localizedString(forIdentifier: Locale.current.identifier) {
                            Text(deviceName)
                                .font(AppFonts.caption)
                                .foregroundColor(AppColors.Text.secondary)
                        }
                    } else {
                        Text(language.displayName)
                            .font(AppFonts.body)
                            .foregroundColor(AppColors.Text.primary)
                        if language.nativeName != language.displayName {
                            Text(language.nativeName)
                                .font(AppFonts.caption)
                                .foregroundColor(AppColors.Text.secondary)
                        }
                    }
                }

                Spacer()

                if isSelected {
                    Image(icon: Icons.Common.success, weight: .bold)
                        .scaledFont(size: 14, weight: .semibold)
                        .foregroundColor(AppColors.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
