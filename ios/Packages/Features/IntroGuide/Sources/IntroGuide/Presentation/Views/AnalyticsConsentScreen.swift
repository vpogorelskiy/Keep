import Analytics
import Assets
import CoreUI
import SwiftUI

/// The intro's usage statistics step (ADR 0050): asks once whether to share anonymous usage
/// statistics and crash reports. Share and Not now have the same weight, and nothing is preselected. The
/// answer can be changed later in About › Support (Settings header card).
///
/// Penpot: page "Analytics Consent", boards "Analytics Consent / Light" and "/ Dark".
struct AnalyticsConsentScreen: View {
    // MARK: - Constructors

    init(onChoice: @escaping (_ shared: Bool) -> Void) {
        self.onChoice = onChoice
    }

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    hero
                    card
                    footnote
                }
                .padding(.top, Spacing.lg)
            }
            buttons
        }
        .padding(.horizontal, Spacing.md)
        .background(AppColors.Background.sheet.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier(UITestIdentifiers.AnalyticsConsent.screen)
        .trackScreen(.analyticsConsent)
    }

    private var hero: some View {
        VStack(spacing: 0) {
            Image(systemName: Icons.IntroGuide.analyticsConsent)
                // swiftlint:disable:next fixed_font_size - the glyph fills the fixed-size hero circle
                .font(.system(size: Constants.heroIconSize))
                .foregroundStyle(AppColors.accent)
                .frame(width: Constants.heroSize, height: Constants.heroSize)
                .background(AppColors.Background.surfaceRaised, in: Circle())
                .accessibilityHidden(true)
                .padding(.bottom, Spacing.sm)
            Text(Strings.IntroGuide.analyticsConsentTitle)
                .font(AppFonts.title1Emphasized)
                .foregroundStyle(AppColors.Text.primary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, Constants.titleSpacing)
            Text(Strings.IntroGuide.analyticsConsentBody)
                .font(AppFonts.subheadline)
                .foregroundStyle(AppColors.Text.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.lg)
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            item(
                Strings.IntroGuide.analyticsConsentItemUsage,
                systemImage: Icons.IntroGuide.analyticsConsentIncluded,
                tint: AppColors.accent,
                showsSeparator: true
            )
            item(
                Strings.IntroGuide.analyticsConsentItemCrashes,
                systemImage: Icons.IntroGuide.analyticsConsentIncluded,
                tint: AppColors.accent,
                showsSeparator: true
            )
            item(
                Strings.IntroGuide.analyticsConsentItemNever,
                systemImage: Icons.IntroGuide.analyticsConsentExcluded,
                tint: AppColors.Text.secondary,
                showsSeparator: false
            )
        }
        .cardBackground(.raised)
    }

    private var footnote: some View {
        Text(Strings.IntroGuide.analyticsConsentFootnote)
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.xs)
    }

    /// Share and Not now: the same style and size, so neither answer is pushed (Guideline 5.1.1(iv)).
    private var buttons: some View {
        VStack(spacing: Spacing.xs) {
            PrimaryActionButton(Strings.IntroGuide.analyticsConsentShare) {
                onChoice(true)
            }
            .accessibilityIdentifier(UITestIdentifiers.AnalyticsConsent.share)
            PrimaryActionButton(Strings.IntroGuide.analyticsConsentNotNow) {
                onChoice(false)
            }
            .accessibilityIdentifier(UITestIdentifiers.AnalyticsConsent.notNow)
        }
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.xxs)
    }

    // MARK: - Private Variables

    private let onChoice: (_ shared: Bool) -> Void

    // MARK: - Constants

    private enum Constants {
        static let heroSize: CGFloat = 64
        static let heroIconSize: CGFloat = 28
        static let titleSpacing: CGFloat = 6
        static let itemIconWidth: CGFloat = 20
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Private Methods

private extension AnalyticsConsentScreen {
    /// A row of the card: what is shared (✓) or never shared (✕). Not tappable.
    func item(
        _ title: String,
        systemImage: String,
        tint: Color,
        showsSeparator: Bool
    ) -> some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: systemImage)
                .font(AppFonts.body)
                .foregroundStyle(tint)
                .frame(width: Constants.itemIconWidth)
                .accessibilityHidden(true)
            Text(title)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.xs)
        .frame(minHeight: Size.touchTarget)
        .overlay(alignment: .bottom) {
            if showsSeparator {
                AppColors.separator
                    .frame(height: Constants.separatorHeight)
                    .padding(.leading, Spacing.md + Constants.itemIconWidth + Spacing.md)
            }
        }
    }
}
