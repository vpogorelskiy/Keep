import Assets
import CoreUI
import Foundation
import Speech
import SwiftUI

/// A settings screen that lets the user choose the speech recognition language.
///
/// Displays "Default (device language)" at the top, followed by all locales from
/// ``VoiceRecognitionLanguage/available`` grouped into Western-European and
/// Eastern-European sections. Unavailable locales (filtered by `SFSpeechRecognizer`) are hidden.
struct VoiceLanguagePickerView: View {

    // MARK: - Init

    /// - Parameters:
    ///   - selectedIdentifier: The currently stored BCP-47 identifier, or `nil` / `"default"` for device language.
    ///   - onSelect: Called with `nil` for "Default" or a BCP-47 identifier for any other row.
    init(
        selectedIdentifier: String?,
        onSelect: @escaping (String?) -> Void
    ) {
        self.selectedIdentifier = selectedIdentifier
        self.onSelect = onSelect
    }

    // MARK: - Body

    var body: some View {
        List {
            Section {
                localeRow(
                    title: Strings.Common.voiceRecognitionLanguageDefault,
                    subtitle: Locale.current.localizedString(forIdentifier: Locale.current.identifier),
                    identifier: nil
                )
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
        .listSectionSpacing(Spacing.betweenSections)
        .navigationTitle(Strings.Common.voiceRecognitionLanguagePickerTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Private

    private let selectedIdentifier: String?
    private let onSelect: (String?) -> Void

    private var effectiveIdentifier: String? {
        guard let id = selectedIdentifier, !id.isEmpty, id != VoiceRecognitionLanguage.defaultIdentifier else {
            return nil
        }
        return id
    }

    private var available: [Locale] { VoiceRecognitionLanguage.available }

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
