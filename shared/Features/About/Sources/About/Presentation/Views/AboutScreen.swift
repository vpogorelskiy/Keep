import AboutApi
import Analytics
import Assets
import CoreUI
import CoreUtilities
import FactoryKit
import MonetizationApi
import SwiftUI

/// Pushed from the Settings header card.
///
/// The app's icon, name and version, then Support (Support Keep, contact, share, and the Share usage
/// statistics switch, ADR 0050), Legal (privacy policy, terms of use) and Acknowledgements (the Icons8 credit
/// and the open-source libraries). Penpot: page "Design mockups", row "About".
struct AboutScreen: View {
    // MARK: - Constructors

    init(usageStatistics: AnalyticsConsentController?) {
        self.usageStatistics = usageStatistics
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                header
                supportSection
                legalSection
                acknowledgementsSection
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .sheetBackground()
        .accessibilityIdentifier(UITestIdentifiers.About.list)
        .navigationTitle(Strings.About.title)
        .navigationBarTitleDisplayMode(.inline)
        .toast($toast)
        .donationSheet(isPresented: $isShowingDonation, source: .about)
        .trackScreen(.about)
    }

    private var header: some View {
        VStack(spacing: Spacing.xxs) {
            if let icon = appInfo.icon {
                icon
                    .resizable()
                    .scaledToFit()
                    .frame(width: Constants.iconSize, height: Constants.iconSize)
                    .clipShape(iconShape)
                    .overlay(iconShape.stroke(AppColors.separator, lineWidth: Constants.iconOutlineWidth))
                    .padding(.bottom, Spacing.sm)
                    .accessibilityHidden(true)
            }
            Text(appInfo.name)
                .font(AppFonts.title1Emphasized)
                .foregroundStyle(AppColors.Text.primary)
            Text(String(format: Strings.About.versionFormat, appInfo.version))
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
                .selectableText()
                .accessibilityIdentifier(UITestIdentifiers.About.version)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.sm)
    }

    private var supportSection: some View {
        section(Strings.About.supportSection) {
            // Hidden when the build has tips off (ADR 0045).
            SupportKeepEntry {
                Button {
                    isShowingDonation = true
                } label: {
                    FormRow(Strings.About.supportApp, icon: Icons.About.supportApp, accessory: .none, showsSeparator: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(UITestIdentifiers.About.supportAppRow)
            }

            Button {
                contactSupport()
            } label: {
                FormRow(
                    Strings.About.contactUs,
                    icon: Icons.About.contactUs,
                    accessory: .none,
                    showsSeparator: true
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.About.contactRow)

            ShareLink(item: AboutLinks.appStore) {
                FormRow(Strings.About.shareApp, icon: Icons.About.shareApp, accessory: .none, showsSeparator: usageStatistics != nil)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.About.shareRow)

            if let usageStatistics {
                FormToggleRow(
                    Strings.About.shareUsageStatistics,
                    icon: Icons.About.usageStatistics,
                    isOn: Binding(
                        get: { usageStatistics.consent.allowsCollection },
                        set: { usageStatistics.choose(shared: $0) }
                    )
                )
                .accessibilityIdentifier(UITestIdentifiers.About.usageStatisticsToggle)
            }
        } footnote: {
            if usageStatistics != nil {
                Text(Strings.About.shareUsageStatisticsFootnote)
            }
        }
    }

    private var legalSection: some View {
        section(Strings.About.legalSection) {
            externalLink(AboutLinks.privacyPolicy, identifier: UITestIdentifiers.About.privacyPolicyRow) {
                FormRow(
                    Strings.About.privacyPolicy,
                    icon: Icons.About.privacyPolicy,
                    accessory: .external,
                    showsSeparator: AboutLinks.termsOfUse != nil
                )
            }
            if let termsOfUse = AboutLinks.termsOfUse {
                externalLink(termsOfUse, identifier: UITestIdentifiers.About.termsOfUseRow) {
                    FormRow(Strings.About.termsOfUse, icon: Icons.About.termsOfUse, accessory: .external)
                }
            }
        }
    }

    private var acknowledgementsSection: some View {
        section(Strings.About.acknowledgementsSection) {
            externalLink(AboutLinks.icons8, identifier: UITestIdentifiers.About.icons8Row) {
                icons8Row
            }
            Button {
                actionHandler.handle(AboutActions.openSourceLibraries)
            } label: {
                FormRow(Strings.About.openSourceLibraries, icon: Icons.About.openSourceLibraries)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.About.openSourceLibrariesRow)
        }
    }

    /// The Icons8 credit their free license asks for: a link to icons8.com.
    ///
    /// Two lines, so it can't be a `FormRow`; the icon column and separator inset match one.
    private var icons8Row: some View {
        HStack(spacing: Spacing.sm) {
            Image(icon: Icons.About.icons8)
                .font(.subheadline)
                .foregroundStyle(AppColors.accent)
                .frame(width: Constants.rowIconSize, height: Constants.rowIconSize)
                .background(AppColors.accentSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Constants.subtitleSpacing) {
                Text(Strings.About.icons8Title)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                Text(Strings.About.icons8Subtitle)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
            }
            Spacer(minLength: Spacing.xs)
            Image(icon: Icons.DesignSystem.externalLink, weight: .bold)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.Text.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.xs)
        .frame(minHeight: Constants.twoLineRowHeight)
        .overlay(alignment: .bottom) {
            AppColors.separator
                .frame(height: Constants.separatorHeight)
                .padding(.leading, Spacing.md + Constants.rowIconSize + Spacing.sm)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: - Private Variables

    @State private var toast: Toast?
    @State private var isShowingDonation = false
    /// The answer to "Share usage statistics"; the switch shows it and changes it right away. `nil` where the app
    /// collects none.
    private let usageStatistics: AnalyticsConsentController?

    @Environment(\.appInfo)
    private var appInfo
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.openURL)
    private var openURL

    private let iconShape = RoundedRectangle(cornerRadius: Constants.iconCornerRadius, style: .continuous)

    // MARK: - Constants

    private enum Constants {
        static let iconSize: CGFloat = 96
        /// The iOS home-screen icon mask: about 22% of the side.
        static let iconCornerRadius: CGFloat = 22
        static let iconOutlineWidth: CGFloat = 1
        /// Same as `FormRow`'s icon circle, so the columns line up.
        static let rowIconSize: CGFloat = 30
        static let subtitleSpacing: CGFloat = 2
        static let twoLineRowHeight: CGFloat = 60
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Private Methods

private extension AboutScreen {
    func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        section(title, content: content) { EmptyView() }
    }

    /// A section with a footnote under its card, like the footnotes in Settings.
    func section<Content: View, Footnote: View>(
        _ title: String,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footnote: () -> Footnote
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(title)
            VStack(spacing: 0) {
                content()
            }
            .cardBackground(.raised)
            footnote()
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
                .padding(.horizontal, Spacing.md)
        }
        .padding(.bottom, Spacing.md)
    }

    /// A row that opens `url` in the browser: a link for VoiceOver, with a hint saying where it goes.
    func externalLink<Label: View>(
        _ url: URL,
        identifier: String,
        @ViewBuilder label: () -> Label
    ) -> some View {
        Link(destination: url, label: label)
            .buttonStyle(.plain)
            .accessibilityHint(Strings.About.opensInBrowserHint)
            .accessibilityIdentifier(identifier)
    }

    /// Opens Mail with the app and device details filled in; without a mail app, copies the address.
    func contactSupport() {
        guard let url = AboutLinks.supportEmail(
            subject: Strings.About.emailSubject,
            body: appInfo.diagnostics
        ) else {
            copySupportAddress()
            return
        }
        openURL(url) { accepted in
            if !accepted {
                copySupportAddress()
            }
        }
    }

    func copySupportAddress() {
        CoreUtilities.Logger.shared.warning("About: no mail app opened, the support address was copied")
        UIPasteboard.general.string = AboutLinks.supportEmailAddress
        toast = Toast(message: Strings.About.emailCopied, icon: Icons.About.copied)
    }
}

#if !os(Android)
#Preview {
    NavigationStack {
        AboutScreen(usageStatistics: Container.shared.analyticsConsentController())
    }
}
#endif
