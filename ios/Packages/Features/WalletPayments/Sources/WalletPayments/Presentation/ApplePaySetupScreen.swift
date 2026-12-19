import Analytics
import Assets
import CoreUI
import SwiftUI
import WalletPaymentsApi

/// Settings › Apple Pay (Penpot page "Apple Pay", boards "Apple Pay / Light|Dark" and
/// "Apple Pay / Light|Dark — Connected"). A new user sees an intro and the Set up checklist; after
/// the first payment, Cards (each with its account) come first, then the Merchants row, and
/// the checklist is all ticks.
struct ApplePaySetupScreen: View {
    // MARK: - Constructors

    init(viewModel: ApplePaySetupViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if viewModel.state.showsCards {
                    cardsSection
                } else {
                    Text(Strings.WalletPayments.intro)
                        .font(AppFonts.subheadline)
                        .foregroundStyle(AppColors.Text.secondary)
                        .padding(.horizontal, Spacing.md)
                        .padding(.bottom, Spacing.md)
                }
                if viewModel.state.showsMerchants {
                    merchantsSection
                }
                setUpSection
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .background(AppColors.Background.sheet)
        .accessibilityIdentifier(UITestIdentifiers.ApplePay.screen)
        .navigationTitle(Strings.WalletPayments.title)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen(.applePay)
        .task {
            await viewModel.start()
        }
        .task(id: scenePhase) {
            // Back from Shortcuts or the Settings app: a step may be done now.
            guard scenePhase == .active else { return }
            await viewModel.reload()
        }
    }

    private var cardsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(Strings.WalletPayments.sectionCards)
            VStack(spacing: 0) {
                ForEach(viewModel.state.cards) { card in
                    cardRow(card, isLast: card.id == viewModel.state.cards.last?.id)
                }
            }
            .cardBackground(.raised)
            footer(Strings.WalletPayments.footerCards)
        }
        .padding(.bottom, Spacing.md)
    }

    private var merchantsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Button {
                actionHandler.handle(WalletPaymentsActions.openMerchants)
            } label: {
                FormRow(
                    Strings.WalletPayments.merchantsTitle,
                    value: String(viewModel.state.merchantCount),
                    systemImage: Icons.WalletPayments.merchants
                )
            }
            .buttonStyle(.plain)
            .cardBackground(.raised)
            .accessibilityIdentifier(UITestIdentifiers.ApplePay.merchantsRow)
            footer(Strings.WalletPayments.footerMerchants)
        }
        .padding(.bottom, Spacing.md)
    }

    private var setUpSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(Strings.WalletPayments.sectionSetUp)
            VStack(spacing: 0) {
                ForEach(ApplePaySetupItem.allCases, id: \.self) { item in
                    stepRow(item, isLast: item == ApplePaySetupItem.allCases.last)
                }
            }
            .cardBackground(.raised)
            footer(Strings.WalletPayments.footerSetUp)
        }
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: ApplePaySetupViewModel
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.openURL)
    private var openURL
    @Environment(\.scenePhase)
    private var scenePhase

    // MARK: - Constants

    private enum Constants {
        static let separatorHeight: CGFloat = 1
        /// The width of `FormRow`'s icon circle, so step text lines up with the Cards rows.
        static let iconColumnWidth: CGFloat = 30
        /// The step text starts where `FormRow` titles do: icon column + spacing.
        static let textInset: CGFloat = Spacing.md + Constants.iconColumnWidth + Spacing.sm
        static let stepTitleSpacing: CGFloat = 2
        static let stepVerticalPadding: CGFloat = 11
    }
}

// MARK: - Private Methods

private extension ApplePaySetupScreen {
    func stepRow(
        _ item: ApplePaySetupItem,
        isLast: Bool
    ) -> some View {
        let isDone = viewModel.state.done.contains(item)
        // A done step keeps its explanation and button, to redo it after the shortcut or its
        // automation was deleted. Allowed notifications have nothing to redo (user, 2026-11-30).
        let showsDetail = !(isDone && item == .allowNotifications)
        // Title and button share the first line; the explanation runs below both, under the title.
        return VStack(alignment: .leading, spacing: Constants.stepTitleSpacing) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: isDone ? Icons.WalletPayments.stepDone : Icons.WalletPayments.stepPending)
                    .font(.title3)
                    .foregroundStyle(isDone ? AppColors.accent : AppColors.Text.tertiary)
                    .frame(width: Constants.iconColumnWidth)
                    .accessibilityHidden(true)
                Text(title(of: item))
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                    .accessibilityValue(isDone ? Strings.WalletPayments.stepDone : Strings.WalletPayments.stepToDo)
                    .accessibilityHint(showsDetail ? detail(of: item) : "")
                    .accessibilityIdentifier(UITestIdentifiers.ApplePay.step(item.rawValue))
                Spacer(minLength: Spacing.xs)
                if showsDetail, let buttonTitle = buttonTitle(of: item, isDone: isDone) {
                    stepButton(buttonTitle, item: item)
                }
            }
            if showsDetail {
                Text(detail(of: item))
                    .font(AppFonts.footnote)
                    .foregroundStyle(
                        item == .testShortcut && !isDone ? AppColors.Money.warning : AppColors.Text.secondary
                    )
                    .padding(.leading, Constants.iconColumnWidth + Spacing.sm)
                    // The title's accessibility hint already reads this text.
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Constants.stepVerticalPadding)
        .frame(minHeight: Size.touchTarget)
        .overlay(alignment: .bottom) {
            if !isLast { separator }
        }
    }

    func stepButton(
        _ title: String,
        item: ApplePaySetupItem
    ) -> some View {
        Button(title) {
            Task { await tap(item) }
        }
        .font(AppFonts.subheadline.weight(.semibold))
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(AppColors.accent)
        .disabled(item == .addShortcut && !viewModel.state.canAddShortcut)
        .fixedSize()
        .accessibilityIdentifier(UITestIdentifiers.ApplePay.stepButton(item.rawValue))
    }

    func cardRow(
        _ card: ApplePayCardRow,
        isLast: Bool
    ) -> some View {
        Menu {
            Picker(card.name, selection: accountBinding(for: card)) {
                Text(Strings.WalletPayments.defaultAccount).tag(String?.none)
                ForEach(viewModel.state.accounts) { account in
                    Text(account.name).tag(String?.some(account.id))
                }
            }
        } label: {
            cardLabel(card, isLast: isLast)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.ApplePay.cardPicker(card.name))
    }

    /// Like `FormRow`, but the card name truncates on one line so the account stays whole
    /// (Wallet's names can be long: "Visa Debit for Priv Individuals").
    func cardLabel(
        _ card: ApplePayCardRow,
        isLast: Bool
    ) -> some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: Icons.WalletPayments.card)
                .font(.subheadline)
                .foregroundStyle(AppColors.accent)
                .frame(width: Constants.iconColumnWidth, height: Constants.iconColumnWidth)
                .background(AppColors.accentSoft, in: Circle())
                .accessibilityHidden(true)
            Text(card.name)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: Spacing.xs)
            Text(card.accountName ?? Strings.WalletPayments.defaultAccount)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.secondary)
                .lineLimit(1)
                .fixedSize()
            Image(systemName: Icons.WalletPayments.accountPicker)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.Text.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: Size.touchTarget)
        .overlay(alignment: .bottom) {
            if !isLast { separator }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    var separator: some View {
        AppColors.separator
            .frame(height: Constants.separatorHeight)
            .padding(.leading, Constants.textInset)
    }

    func footer(_ text: String) -> some View {
        Text(text)
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
            .padding(.horizontal, Spacing.md)
    }

    func accountBinding(for card: ApplePayCardRow) -> Binding<String?> {
        Binding(
            get: { card.accountId },
            set: { accountId in
                Task { await viewModel.assign(accountId: accountId, toCard: card.name) }
            }
        )
    }

    func tap(_ item: ApplePaySetupItem) async {
        guard let url = await viewModel.tapped(item) else { return }
        openURL(url)
    }

    func title(of item: ApplePaySetupItem) -> String {
        switch item {
        case .addShortcut: Strings.WalletPayments.stepAddShortcut
        case .testShortcut: Strings.WalletPayments.stepTestShortcut
        case .turnOnAutomation: Strings.WalletPayments.stepTurnOnAutomation
        case .allowNotifications: Strings.WalletPayments.stepAllowNotifications
        case .firstPayment: Strings.WalletPayments.stepFirstPayment
        }
    }

    func detail(of item: ApplePaySetupItem) -> String {
        switch item {
        case .addShortcut: Strings.WalletPayments.stepAddShortcutDetail
        case .testShortcut: Strings.WalletPayments.stepTestShortcutDetail
        case .turnOnAutomation: Strings.WalletPayments.stepTurnOnAutomationDetail
        case .allowNotifications: Strings.WalletPayments.stepAllowNotificationsDetail
        case .firstPayment: Strings.WalletPayments.stepFirstPaymentDetail
        }
    }

    /// "… Again" once the step is done. Allow also opens the Settings app when notifications were
    /// turned off there (`ApplePaySetupViewModel.tapped`).
    func buttonTitle(
        of item: ApplePaySetupItem,
        isDone: Bool
    ) -> String? {
        switch item {
        case .addShortcut: isDone ? Strings.WalletPayments.buttonAddAgain : Strings.WalletPayments.buttonAdd
        case .testShortcut, .turnOnAutomation:
            isDone ? Strings.WalletPayments.buttonOpenAgain : Strings.WalletPayments.buttonOpen
        case .allowNotifications: Strings.WalletPayments.buttonAllow
        case .firstPayment: nil
        }
    }
}
