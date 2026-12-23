import Analytics
import Assets
import CoreUI
import SwiftUI

/// The one-time support card Integration places at the top of Overview.
///
/// It matches Penpot "Overview / Light — Support Card". It draws nothing until `SupportCardViewModel.evaluate()` decides to show it.
public struct SupportCard: View {
    // MARK: - Constructors

    public init(viewModel: SupportCardViewModel) {
        self.viewModel = viewModel
    }

    // MARK: - UI Structure

    public var body: some View {
        if viewModel.isVisible {
            card
                .donationSheet(isPresented: $isShowingDonation, source: .supportCard)
                .onChange(of: isShowingDonation) { _, isShowing in
                    if !isShowing { viewModel.donationSheetClosed() }
                }
        }
    }

    private var card: some View {
        HStack(alignment: .top, spacing: 0) {
            HStack(alignment: .top, spacing: Spacing.sm) {
                Image(systemName: Icons.Monetization.supportCard)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.accent)
                    .frame(width: Size.iconContainer, height: Size.iconContainer)
                    .background(AppColors.accentSoft, in: Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(Strings.Monetization.supportCardTitle)
                        .font(AppFonts.headline)
                        .foregroundStyle(AppColors.Text.primary)
                        .accessibilityAddTraits(.isHeader)
                    Text(Strings.Monetization.supportCardMessage)
                        .font(AppFonts.subheadline)
                        .foregroundStyle(AppColors.Text.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    supportButton
                        .padding(.top, Spacing.xs)
                }
            }
            Spacer(minLength: 0)
            dismissButton
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.SupportCard.root)
    }

    private var supportButton: some View {
        Button {
            isShowingDonation = true
        } label: {
            Text(Strings.Monetization.title)
                .font(AppFonts.subheadlineEmphasized)
                .foregroundStyle(AppColors.accent)
                .padding(.horizontal, Spacing.md)
                .frame(minHeight: Constants.buttonHeight)
                .background(AppColors.accentSoft, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.SupportCard.supportButton)
    }

    /// The glyph sits where Penpot puts it; the 44 pt tap area reaches into the card's padding.
    private var dismissButton: some View {
        Button {
            withAnimation { viewModel.dismiss() }
        } label: {
            Image(systemName: Icons.Monetization.supportCardDismiss)
                .font(AppFonts.footnoteEmphasized)
                .foregroundStyle(AppColors.Text.tertiary)
                .frame(width: Size.touchTarget, height: Size.touchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, -Spacing.sm)
        .padding(.trailing, -Spacing.sm)
        .accessibilityLabel(Strings.Common.close)
        .accessibilityIdentifier(UITestIdentifiers.SupportCard.dismissButton)
    }

    // MARK: - Private Variables

    @ObservedObject private var viewModel: SupportCardViewModel
    @State private var isShowingDonation = false

    // MARK: - Constants

    private enum Constants {
        static let buttonHeight: CGFloat = 34
    }
}
