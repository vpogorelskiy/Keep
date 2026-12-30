import AboutApi
import Analytics
import Assets
import CoreUI
import SwiftUI

/// The full license of one open-source library, as bundled with the app (selectable, so it can be
/// copied). The title is the library's name; the license text stays in English.
struct LicenseTextScreen: View {
    // MARK: - Constructors

    init(
        library: OpenSourceLibrary,
        text: String?
    ) {
        self.library = library
        self.text = text
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(text ?? library.url.absoluteString)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Spacing.md)
                    .cardBackground(.raised)
                    .accessibilityIdentifier(UITestIdentifiers.About.licenseText)
                Link(library.url.absoluteString, destination: library.url)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.accent)
                    .padding(.horizontal, Spacing.md)
                    .frame(minHeight: Size.touchTarget)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .background(AppColors.Background.sheet)
        .navigationTitle(library.name)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen(.licenseText)
    }

    // MARK: - Private Variables

    private let library: OpenSourceLibrary
    private let text: String?
}
