import Assets
import CoreUI
import Foundation
import SwiftUI

/// A settings screen that lets the user choose the speech recognition language.
///
/// Displays "Default (device language)" at the top, followed by the available locales grouped into
/// Western-European and Eastern-European sections.
struct VoiceLanguagePickerView: View {

    // MARK: - Init

    /// - Parameters:
    ///   - available: The locales to choose from.
    ///   - deviceLocale: The locale "Default" stands for.
    ///   - selectedIdentifier: The currently stored BCP-47 identifier, or `nil` / `"default"` for device language.
    ///   - onSelect: Called with `nil` for "Default" or a BCP-47 identifier for any other row.
    init(
        available: [Locale],
        deviceLocale: Locale,
        selectedIdentifier: String?,
        onSelect: @escaping (String?) -> Void
    ) {
        self.available = available
        self.deviceLocale = deviceLocale
        self.selectedIdentifier = selectedIdentifier
        self.onSelect = onSelect
    }

    // MARK: - Body

    var body: some View {
        List {
            Section {
                localeRow(
                    title: Strings.Common.voiceRecognitionLanguageDefault,
                    subtitle: VoiceRecognitionLanguage.displayName(for: deviceLocale),
                    identifier: nil
                )
                .systemListRowBackground()
            }

            if !westernLocales.isEmpty {
                Section(header: Text(Strings.Common.voiceLanguageSectionWestern)) {
                    ForEach(westernLocales, id: \.identifier, content: availableLocaleRow)
                }
            }

            if !easternLocales.isEmpty {
                Section(header: Text(Strings.Common.voiceLanguageSectionEastern)) {
                    ForEach(easternLocales, id: \.identifier, content: availableLocaleRow)
                }
            }
        }
        .systemListBackground()
        .sectionSpacing(Spacing.betweenSections)
        .navigationTitle(Strings.Common.voiceRecognitionLanguagePickerTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Private

    private let available: [Locale]
    private let deviceLocale: Locale
    private let selectedIdentifier: String?
    private let onSelect: (String?) -> Void

    private var effectiveIdentifier: String? {
        guard let id = selectedIdentifier, !id.isEmpty, id != VoiceRecognitionLanguage.defaultIdentifier else {
            return nil
        }
        return id
    }

    private static let westernSet: Set<String> = [
        "en-US", "en-GB", "en-AU", "en-CA", "en-IE",
        "de-DE", "de-AT", "de-CH",
        "es-ES", "es-US", "es-MX",
        "it-IT", "it-CH",
        "fr-FR", "fr-CA", "fr-BE", "fr-CH",
        "pt-PT", "pt-BR",
        "nl-NL", "nl-BE",
        "sv-SE", "nb-NO", "da-DK", "fi-FI",
        "el-GR", "tr-TR",
    ]

    private var westernLocales: [Locale] {
        available.filter { Self.westernSet.contains($0.identifier) }
    }

    private var easternLocales: [Locale] {
        available.filter { !Self.westernSet.contains($0.identifier) }
    }

    @ViewBuilder
    private func availableLocaleRow(_ locale: Locale) -> some View {
        localeRow(
            title: VoiceRecognitionLanguage.displayName(for: locale),
            subtitle: VoiceRecognitionLanguage.nativeDisplayName(for: locale),
            identifier: locale.identifier
        )
        .systemListRowBackground()
    }

    @ViewBuilder
    private func localeRow(title: String, subtitle: String?, identifier: String?) -> some View {
        Button {
            onSelect(identifier)
        } label: {
            HStack(spacing: Spacing.md) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(AppFonts.body)
                        .foregroundColor(AppColors.Text.primary)
                    if let subtitle, subtitle != title {
                        Text(subtitle)
                            .font(AppFonts.caption)
                            .foregroundColor(AppColors.Text.secondary)
                    }
                }
                Spacer()
                if effectiveIdentifier == identifier {
                    Image(icon: "glyph.check", weight: .bold)
                        .scaledFont(size: 14, weight: .semibold)
                        .foregroundColor(AppColors.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
