import Analytics
import Assets
import CoreUI
import MonetizationApi
import SwiftUI

/// The donation sheet, which the UI calls tips.
///
/// It shows a hero, the three options (tapping one selects it), the amount (the selection × a stepper),
/// the Tip button that buys it, and the thank-you state after a purchase. It matches Penpot page
/// "Support Keep" and is opened with `.donationSheet(isPresented:source:)`.
struct DonationScreen: View {
    // MARK: - Constructors

    init(viewModel: @autoclosure @escaping () -> DonationViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel())
    }

    // MARK: - UI Structure

    var body: some View {
        NavigationStack {
            // A real container, not `Group`: a Group passes the root identifier below on to each child.
            ZStack {
                if viewModel.content == .thankYou {
                    thankYou
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            hero
                            if let message = viewModel.message {
                                messageCard(message)
                                    .padding(.top, Spacing.lg)
                            }
                            optionsSection
                                .padding(.top, viewModel.message == nil ? Spacing.lg : Spacing.md)
                        }
                        .padding(.horizontal, Spacing.md)
                        .padding(.top, Constants.contentTopInset)
                        .padding(.bottom, Spacing.md)
                    }
                }
            }
            .background(AppColors.Background.sheet)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Donation.root)
            // No title in the bar: "Support Keep" is the hero's heading.
            .navigationBarTitleDisplayMode(.inline)
            .toolbarWithoutSystemGlass {
                ToolbarItem(placement: .cancellationAction) {
                    GlassIconButton(systemName: Icons.DesignSystem.close, accessibilityLabel: Strings.Common.close) {
                        analytics.track(.closeTapped(screen: .donation))
                        dismiss()
                    }
                    .accessibilityIdentifier(UITestIdentifiers.Donation.closeButton)
                }
            }
        }
        .trackScreen(.donation)
        .task { await viewModel.load() }
        .onChange(of: viewModel.message) { _, message in
            // The message appears above the options without moving focus, so VoiceOver reads it out.
            if let message { AccessibilityNotification.Announcement(message.title).post() }
        }
    }

    private var hero: some View {
        VStack(spacing: 0) {
            heroIcon(size: Constants.heroSize)
            Text(Strings.Monetization.title)
                .font(AppFonts.title1Emphasized)
                .foregroundStyle(AppColors.Text.primary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, Spacing.sm)
            Text(Strings.Monetization.subtitle)
                .font(AppFonts.subheadline)
                .foregroundStyle(AppColors.Text.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, Spacing.xxs)
                .padding(.horizontal, Constants.subtitleInset)
        }
    }

    @ViewBuilder private var optionsSection: some View {
        switch viewModel.content {
        case .loading:
            VStack(spacing: Spacing.lg) {
                tierList(options: nil)
                amountSection(option: nil)
            }
        case .options(let options):
            VStack(spacing: Spacing.lg) {
                tierList(options: options)
                amountSection(option: viewModel.selectedOption)
            }
        case .unavailable:
            unavailableCard
        case .thankYou:
            EmptyView()
        }
    }

    private var unavailableCard: some View {
        VStack(spacing: 0) {
            Image(systemName: Icons.Monetization.unavailable)
                .font(.title2)
                .foregroundStyle(AppColors.Text.secondary)
                .accessibilityHidden(true)
            Text(Strings.Monetization.unavailableTitle)
                .font(AppFonts.headline)
                .foregroundStyle(AppColors.Text.primary)
                .multilineTextAlignment(.center)
                .padding(.top, Spacing.sm)
            Text(Strings.Monetization.unavailableMessage)
                .font(AppFonts.subheadline)
                .foregroundStyle(AppColors.Text.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, Spacing.xxs)
            Button(Strings.Common.tryAgain) {
                Task { await viewModel.load() }
            }
            .font(AppFonts.subheadlineEmphasized)
            .foregroundStyle(AppColors.accent)
            .padding(.horizontal, Spacing.lg)
            .frame(minHeight: Size.touchTarget)
            .background(AppColors.accentSoft, in: Capsule())
            .contentShape(Capsule())
            .accessibilityIdentifier(UITestIdentifiers.Donation.tryAgain)
            .padding(.top, Spacing.md)
        }
        .frame(maxWidth: .infinity)
        .padding(Spacing.md)
        .cardBackground(.raised)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Donation.unavailable)
    }

    private var thankYou: some View {
        VStack(spacing: 0) {
            Spacer()
            heroIcon(size: Constants.thankYouHeroSize)
            Text(Strings.Monetization.thankYouTitle)
                .font(AppFonts.title1Emphasized)
                .foregroundStyle(AppColors.Text.primary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                // On the heading, not the container: as the sheet's only content, the container merges
                // into the sheet's root element and loses its own identifier.
                .accessibilityIdentifier(UITestIdentifiers.Donation.thankYou)
                .padding(.top, Spacing.lg)
            Text(Strings.Monetization.thankYouMessage)
                .font(AppFonts.subheadline)
                .foregroundStyle(AppColors.Text.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, Spacing.xs)
                .padding(.horizontal, Constants.subtitleInset)
            Spacer()
            PrimaryActionButton(Strings.Common.done) { dismiss() }
                .accessibilityIdentifier(UITestIdentifiers.Donation.done)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.sm)
        .onAppear {
            AccessibilityNotification.Announcement(Strings.Monetization.thankYouTitle).post()
        }
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: DonationViewModel
    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.analyticsService)
    private var analytics: any AnalyticsService

    // MARK: - Constants

    private enum Constants {
        static let heroSize: CGFloat = 64
        static let thankYouHeroSize: CGFloat = 88
        /// Below the navigation bar, which holds the close button.
        static let contentTopInset: CGFloat = 0
        static let subtitleInset: CGFloat = 25
        static let titleSpacing: CGFloat = 2
        static let tierIconSize: CGFloat = 36
        static let pillMinWidth: CGFloat = 74
        static let pillHeight: CGFloat = 34
        static let dimmedOpacity: Double = 0.4
        static let selectedBorderWidth: CGFloat = 2
        /// A stand-in price for the loading placeholder, as wide as a real one.
        static let placeholderPrice = "€0.00"
    }
}

// MARK: - Private Methods

private extension DonationScreen {
    func heroIcon(size: CGFloat) -> some View {
        Image(systemName: Icons.Monetization.hero)
            .font(size > Constants.heroSize ? .largeTitle : .title)
            .foregroundStyle(AppColors.accent)
            .frame(width: size, height: size)
            .background(AppColors.accentSoft, in: Circle())
            .accessibilityHidden(true)
    }

    /// The three options; `options` is nil while they load.
    func tierList(options: [DonationOption]?) -> some View {
        VStack(spacing: 0) {
            ForEach(DonationProductId.allCases, id: \.self) { id in
                tierRow(id, option: options?.first { $0.id == id }, isLoading: options == nil, isLast: id == DonationProductId.allCases.last)
            }
        }
        .cardBackground(.raised)
    }

    func tierRow(
        _ id: DonationProductId,
        option: DonationOption?,
        isLoading: Bool,
        isLast: Bool
    ) -> some View {
        let isSelected = viewModel.selection == id
        let isDimmed = viewModel.isPurchasing && !isSelected
        return Button {
            viewModel.select(id)
        } label: {
            tierLabel(id, option: option, isLoading: isLoading, isSelected: isSelected)
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: Size.row)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if !isLast {
                    AppColors.separator
                        .frame(height: 1)
                        .padding(.leading, Spacing.md + Constants.tierIconSize + Spacing.sm)
                }
            }
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous)
                        .strokeBorder(AppColors.accent, lineWidth: Constants.selectedBorderWidth)
                }
            }
        }
        .buttonStyle(.plain)
        // Not `.disabled`: it would also dim the names while prices load.
        .allowsHitTesting(option != nil && !viewModel.isPurchasing)
        .opacity(isDimmed ? Constants.dimmedOpacity : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(id.title)
        .accessibilityValue(option?.displayPrice ?? "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(UITestIdentifiers.Donation.tier(id.rawValue))
    }

    func tierLabel(
        _ id: DonationProductId,
        option: DonationOption?,
        isLoading: Bool,
        isSelected: Bool
    ) -> some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: id.icon)
                .font(.body)
                .foregroundStyle(AppColors.accent)
                .frame(width: Constants.tierIconSize, height: Constants.tierIconSize)
                .background(AppColors.accentSoft, in: Circle())
            Text(id.title)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
            Spacer(minLength: Spacing.xs)
            pricePill(option, isLoading: isLoading)
            // Selection is shown by the outline and this mark, never by color alone.
            Image(systemName: isSelected ? Icons.DesignSystem.selected : Icons.DesignSystem.unselected)
                .font(.title3)
                .foregroundStyle(isSelected ? AppColors.accent : AppColors.Text.tertiary)
        }
    }

    func pricePill(
        _ option: DonationOption?,
        isLoading: Bool
    ) -> some View {
        Text(option?.displayPrice ?? Constants.placeholderPrice)
            .font(AppFonts.subheadlineEmphasized)
            .foregroundStyle(AppColors.accent)
            .fixedSize()
            .padding(.horizontal, Spacing.sm)
            .frame(minWidth: Constants.pillMinWidth, minHeight: Constants.pillHeight)
            .background(isLoading ? AppColors.Fill.placeholder : AppColors.accentSoft, in: Capsule())
            .redacted(reason: isLoading ? .placeholder : [])
    }

    /// The selected option × a stepper, and the Tip button that buys it. `option` is nil while the
    /// options load.
    func amountSection(option: DonationOption?) -> some View {
        let isDimmed = option == nil || viewModel.isPurchasing
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(Strings.Monetization.customSection)
            HStack(spacing: Spacing.sm) {
                VStack(alignment: .leading, spacing: Constants.titleSpacing) {
                    Text(Strings.Monetization.customTitle)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.primary)
                    Text(option.map { Strings.Monetization.customDetail(price: $0.displayPrice, count: viewModel.quantity) } ?? Constants.placeholderPrice)
                        .font(AppFonts.subheadline)
                        .foregroundStyle(AppColors.Text.secondary)
                        .redacted(reason: option == nil ? .placeholder : [])
                }
                Spacer(minLength: Spacing.xs)
                Stepper(Strings.Monetization.quantityLabel, value: $viewModel.quantity, in: DonationQuantity.range)
                    .labelsHidden()
                    .accessibilityValue(String(viewModel.quantity))
                    .accessibilityIdentifier(UITestIdentifiers.Donation.stepper)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .cardBackground(.raised)
            .disabled(isDimmed)
            .opacity(isDimmed ? Constants.dimmedOpacity : 1)

            PrimaryActionButton(
                viewModel.total.map(Strings.Monetization.tipButton) ?? Strings.Monetization.tipButtonNoPrice,
                isEnabled: option != nil,
                isLoading: viewModel.isPurchasing
            ) {
                Task { await viewModel.buy() }
            }
            .accessibilityIdentifier(UITestIdentifiers.Donation.customButton)
            .padding(.top, Spacing.xs)

            footnote
                .padding(.top, Spacing.xs)
        }
    }

    var footnote: some View {
        Text(Strings.Monetization.footnote)
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Constants.subtitleInset)
    }

    func messageCard(_ message: DonationViewModel.Message) -> some View {
        HStack(alignment: .center, spacing: Spacing.sm) {
            Image(systemName: message.icon)
                .font(.title3)
                .foregroundStyle(message == .failed ? AppColors.Money.negative : AppColors.Text.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Constants.titleSpacing) {
                Text(message.title)
                    .font(AppFonts.headline)
                    .foregroundStyle(AppColors.Text.primary)
                Text(message.body)
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.md)
        .cardBackground(.raised)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(UITestIdentifiers.Donation.message)
    }
}

private extension DonationViewModel.Message {
    var icon: String {
        switch self {
        case .pending: Icons.Monetization.pending
        case .failed: Icons.Monetization.failed
        }
    }

    var title: String {
        switch self {
        case .pending: Strings.Monetization.pendingTitle
        case .failed: Strings.Monetization.failedTitle
        }
    }

    var body: String {
        switch self {
        case .pending: Strings.Monetization.pendingMessage
        case .failed: Strings.Monetization.failedMessage
        }
    }
}

private extension DonationProductId {
    var title: String {
        switch self {
        case .one: Strings.Monetization.tierOne
        case .ten: Strings.Monetization.tierTen
        case .twentyFive: Strings.Monetization.tierTwentyFive
        }
    }

    var icon: String {
        switch self {
        case .one: Icons.Monetization.tierOne
        case .ten: Icons.Monetization.tierTen
        case .twentyFive: Icons.Monetization.tierTwentyFive
        }
    }
}
