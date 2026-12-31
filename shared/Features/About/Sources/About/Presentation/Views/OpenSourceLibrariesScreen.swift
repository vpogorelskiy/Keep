import AboutApi
import Analytics
import Assets
import CoreUI
import SwiftUI

/// About → Open-source libraries: every third-party library linked into the app with its license
/// name. A row pushes the full license text.
struct OpenSourceLibrariesScreen: View {
    // MARK: - Constructors

    init(libraries: [OpenSourceLibrary]) {
        self.libraries = libraries
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(libraries) { library in
                    Button {
                        actionHandler.handle(AboutActions.license(library: library))
                    } label: {
                        row(for: library, showsSeparator: library.id != libraries.last?.id)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(UITestIdentifiers.About.libraryRow(id: library.id))
                }
            }
            .cardBackground(.raised)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .background(AppColors.Background.sheet)
        .accessibilityIdentifier(UITestIdentifiers.About.librariesList)
        .navigationTitle(Strings.About.openSourceLibraries)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen(.openSourceLibraries)
    }

    // MARK: - Private Variables

    @Environment(\.actionHandler)
    private var actionHandler

    private let libraries: [OpenSourceLibrary]

    // MARK: - Constants

    private enum Constants {
        static let subtitleSpacing: CGFloat = 2
        static let rowHeight: CGFloat = 60
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Private Methods

private extension OpenSourceLibrariesScreen {
    /// Name over license, so long names ("Google Ads On-Device Conversion") don't push the license
    /// out of view.
    func row(
        for library: OpenSourceLibrary,
        showsSeparator: Bool
    ) -> some View {
        HStack(spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: Constants.subtitleSpacing) {
                Text(library.name)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                Text(library.license)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
            }
            Spacer(minLength: Spacing.xs)
            Image(icon: Icons.DesignSystem.chevronRight, weight: .bold)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.Text.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.xs)
        .frame(minHeight: Constants.rowHeight)
        .overlay(alignment: .bottom) {
            if showsSeparator {
                AppColors.separator
                    .frame(height: Constants.separatorHeight)
                    .padding(.leading, Spacing.md)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#if !os(Android)
#Preview {
    NavigationStack {
        OpenSourceLibrariesScreen(libraries: OpenSourceLibraryCatalog.libraries())
    }
}
#endif
