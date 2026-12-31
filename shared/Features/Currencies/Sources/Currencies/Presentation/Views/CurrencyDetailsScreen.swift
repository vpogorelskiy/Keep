import Assets
import CoreUI
import CoreUtilities
import CurrenciesApi
import SwiftUI

/// Currency details: header, exchange rate (both directions, custom rate), pin, accounts and the
/// Default Currency switch. Edits apply on ✓. The default currency shows an explanation instead
/// of rates and has nothing to confirm.
public struct CurrencyDetailsScreen: View {
    // MARK: - Constructors

    public init(viewModel: CurrencyDetailsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - UI Structure

    public var body: some View {
        List {
            headerSection
            if viewModel.isDefault {
                defaultSection
            } else if viewModel.isRateSectionVisible {
                rateSection
            }
            pinSection
            accountsSection
            if !viewModel.isDefault {
                makeDefaultSection
            }
        }
        .listStyle(.insetGrouped)
        .sectionSpacing(Spacing.betweenSections)
        .scrollContentBackground(.hidden)
        .sheetBackground()
        .scrollDismissesKeyboard(.interactively)
        // No bar title: the header below shows the name, as in the mockup.
        .navigationBarTitleDisplayMode(.inline)
        .toolbarWithoutSystemGlass {
            if !viewModel.isDefault {
                ToolbarItem(placement: .confirmationAction) { confirmButton }
            }
        }
        .accessibilityIdentifier(UITestIdentifiers.Currencies.details)
        .task { await viewModel.load() }
    }

    private var confirmButton: some View {
        ConfirmButton(accessibilityLabel: Strings.Common.save, isEnabled: viewModel.canSave) {
            if viewModel.save() { dismiss() }
        }
        .accessibilityIdentifier(UITestIdentifiers.Currencies.saveButton)
    }

    private var headerSection: some View {
        Section {
            VStack(spacing: Spacing.xs) {
                CurrencyBadge(symbol: viewModel.currency.symbol, diameter: Constants.badgeSize)
                Text(viewModel.currency.localizedName)
                    .font(AppFonts.title2)
                    .foregroundStyle(AppColors.Text.primary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(viewModel.codeLine)
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.secondary)
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
    }

    private var defaultSection: some View {
        Section {
            iconLabel(Strings.Currencies.defaultCurrency, icon: Icons.Currencies.defaultCurrency)
                .listRowBackground(AppColors.Background.surfaceRaised)
                .accessibilityIdentifier(UITestIdentifiers.Currencies.defaultCurrencyRow)
        } footer: {
            Text(Strings.Currencies.defaultFooter)
        }
    }

    private var rateSection: some View {
        Section {
            HStack {
                Text(viewModel.unitLabel)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                Spacer(minLength: Spacing.xs)
                if viewModel.isCustomRateEnabled {
                    customRateField
                } else {
                    Text(viewModel.rateValue ?? Strings.Currencies.noRate)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.secondary)
                        .accessibilityIdentifier(UITestIdentifiers.Currencies.rateValue)
                }
            }
            // Combining would swallow the field, so VoiceOver couldn't edit it.
            .accessibilityElement(children: viewModel.isCustomRateEnabled ? .contain : .combine)
            if let inverse = viewModel.inverseRateValue {
                HStack {
                    Text(viewModel.inverseUnitLabel)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.primary)
                    Spacer(minLength: Spacing.xs)
                    Text(inverse)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            Toggle(Strings.Currencies.customRate, isOn: Binding(
                get: { viewModel.isCustomRateEnabled },
                set: { viewModel.setCustomRateEnabled($0) }
            ))
            .tint(AppColors.accent)
            .accessibilityIdentifier(UITestIdentifiers.Currencies.customRateToggle)
        } header: {
            CurrencySectionHeader(Strings.Currencies.exchangeRate)
        } footer: {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                if let error = viewModel.rateError {
                    Text(error)
                        .foregroundStyle(AppColors.Money.negative)
                }
                Text(viewModel.rateFooter)
                if !viewModel.isCustomRateEnabled, let url = Constants.ratesProviderURL {
                    Link(Strings.Currencies.ratesAttribution, destination: url)
                        .font(AppFonts.footnote)
                        .tint(AppColors.accent)
                }
            }
        }
        .listRowBackground(AppColors.Background.surfaceRaised)
    }

    private var customRateField: some View {
        HStack(spacing: Spacing.xs) {
            TextField(Strings.Currencies.exchangeRate, text: $viewModel.customRateText)
                .plainTextField()
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .padding(.horizontal, Spacing.xs)
                .padding(.vertical, Spacing.xxs)
                .frame(maxWidth: Constants.rateFieldWidth)
                .background(AppColors.Control.track, in: RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous))
                .accessibilityIdentifier(UITestIdentifiers.Currencies.rateField)
            Text(viewModel.defaultCurrencyId)
                .foregroundStyle(AppColors.Text.secondary)
        }
    }

    private var pinSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { viewModel.isPinned || viewModel.isPinToggleLocked },
                set: { viewModel.isPinned = $0 }
            )) {
                iconLabel(Strings.Currencies.pinToTop, icon: Icons.Currencies.pinRow)
            }
            .tint(AppColors.accent)
            .disabled(viewModel.isPinToggleLocked)
            .listRowBackground(AppColors.Background.surfaceRaised)
            .accessibilityIdentifier(UITestIdentifiers.Currencies.pinToggle)
        } footer: {
            if let footer = viewModel.pinFooter {
                Text(footer)
            }
        }
    }

    @ViewBuilder private var accountsSection: some View {
        if !viewModel.accounts.isEmpty {
            Section {
                ForEach(viewModel.accounts) { account in
                    HStack {
                        iconLabel(account.name, icon: Icons.Currencies.account)
                        Spacer(minLength: Spacing.xs)
                        Text(account.totalBalance.decimal.formatted(.currency(code: account.currencyCode).locale(.app)))
                            .font(AppFonts.body)
                            .monospacedDigit()
                            .foregroundStyle(AppColors.Text.secondary)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    .listRowBackground(AppColors.Background.surfaceRaised)
                }
            } header: {
                CurrencySectionHeader(Strings.Currencies.sectionAccounts)
            }
        }
    }

    private var makeDefaultSection: some View {
        Section {
            Toggle(isOn: $viewModel.makesDefault) {
                iconLabel(Strings.Currencies.defaultCurrency, icon: Icons.Currencies.defaultCurrency)
            }
            .tint(AppColors.accent)
            .listRowBackground(AppColors.Background.surfaceRaised)
            .accessibilityIdentifier(UITestIdentifiers.Currencies.makeDefaultToggle)
        } footer: {
            Text(Strings.Currencies.makeDefaultFooter)
        }
    }

    // MARK: - Private Variables

    @State private var viewModel: CurrencyDetailsViewModel
    @Environment(\.dismiss)
    private var dismiss

    // MARK: - Constants

    private enum Constants {
        static let badgeSize: CGFloat = 60
        static let iconSize: CGFloat = 30
        static let rateFieldWidth: CGFloat = 140
        static let ratesProviderURL = URL(string: "https://www.exchangerate-api.com")
    }
}

// MARK: - Private Methods

private extension CurrencyDetailsScreen {
    func iconLabel(_ title: String, icon: String) -> some View {
        HStack(spacing: Spacing.sm) {
            Image(icon: icon)
                .font(AppFonts.subheadline)
                .foregroundStyle(AppColors.accent)
                .frame(width: Constants.iconSize, height: Constants.iconSize)
                .background(AppColors.accentSoft, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
        }
    }
}
