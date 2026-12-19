import Assets
import CoreUI
import CurrenciesApi
import SwiftUI

/// The currencies list in both modes: a picker (account currency, default currency) and the
/// management list (Settings › Currencies). Pinned currencies sit on top and appear only there.
public struct CurrenciesScreen: View {
    // MARK: - Constructors

    public init(viewModel: CurrenciesViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    public var body: some View {
        List {
            switch viewModel.state {
            case .idle, .loading:
                EmptyView()
            case .loaded:
                if viewModel.isSearching {
                    searchSection
                } else {
                    defaultSection
                    pinnedSection
                    allSection
                }
            case .error(let message):
                Text(message)
                    .foregroundStyle(AppColors.Money.negative)
                    .listRowBackground(AppColors.Background.surfaceRaised)
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Spacing.betweenSections)
        .scrollContentBackground(.hidden)
        .background(AppColors.Background.sheet)
        .overlay {
            if viewModel.isSearching, viewModel.searchResults.isEmpty, case .loaded = viewModel.state {
                ContentUnavailableView.search(text: viewModel.searchQuery)
            }
        }
        .accessibilityIdentifier(UITestIdentifiers.Currencies.list)
        .navigationTitle(viewModel.title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $viewModel.searchQuery,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: Strings.Currencies.searchPlaceholder
        )
        .onAppear {
            viewModel.load()
            Task { await viewModel.reloadAccounts() }
        }
    }

    @ViewBuilder private var defaultSection: some View {
        if let currency = viewModel.defaultCurrency {
            Section {
                row(currency, section: .defaultCurrency)
            } header: {
                CurrencySectionHeader(Strings.Currencies.defaultCurrency)
            }
        }
    }

    @ViewBuilder private var pinnedSection: some View {
        let pinned = viewModel.pinnedCurrencies
        if !pinned.isEmpty {
            Section {
                ForEach(pinned) { row($0, section: .pinned) }
            } header: {
                CurrencySectionHeader(Strings.Currencies.sectionPinned)
            } footer: {
                Text(viewModel.isManaging ? viewModel.ratesFooter : Strings.Currencies.pinnedFooter)
            }
        }
    }

    private var allSection: some View {
        Section {
            ForEach(viewModel.otherCurrencies) { row($0, section: .all) }
        } header: {
            CurrencySectionHeader(Strings.Currencies.sectionAll)
        }
    }

    private var searchSection: some View {
        Section {
            ForEach(viewModel.searchResults) { row($0, section: .search) }
        }
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: CurrenciesViewModel
    @Environment(\.actionHandler)
    private var actionHandler

    // MARK: - Constants

    private enum Constants {
        /// No vertical insets: `CurrencyRow` sets its own height.
        static let rowInsets = EdgeInsets(top: 0, leading: Spacing.md, bottom: 0, trailing: Spacing.md)
    }
}

// MARK: - Private Methods

private extension CurrenciesScreen {
    func row(_ currency: Currency, section: CurrencyListSection) -> some View {
        let isSelected = currency.id == viewModel.selectedCurrencyId
        return Button {
            actionHandler.handle(CurrenciesActions.selectCurrency(currency))
        } label: {
            CurrencyRow(
                currency: currency,
                subtitle: viewModel.subtitle(for: currency, in: section),
                accessory: accessory(isSelected: isSelected),
                showsPinGlyph: section == .search && viewModel.isPinned(currency)
            )
        }
        .listRowInsets(Constants.rowInsets)
        .listRowBackground(AppColors.Background.surfaceRaised)
        .accessibilityIdentifier(UITestIdentifiers.Currencies.row(code: currency.id))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            pinButton(for: currency)
        }
        .contextMenu {
            pinButton(for: currency)
        }
    }

    func accessory(isSelected: Bool) -> CurrencyRow.Accessory {
        if viewModel.isManaging { return .chevron }
        return isSelected ? .checkmark : .none
    }

    @ViewBuilder
    func pinButton(for currency: Currency) -> some View {
        if viewModel.canTogglePin(currency) {
            let isPinned = viewModel.isPinned(currency)
            Button {
                withAnimation { viewModel.togglePin(currency) }
            } label: {
                Label(
                    isPinned ? Strings.Currencies.unpin : Strings.Currencies.pin,
                    systemImage: isPinned ? Icons.Currencies.unpin : Icons.Currencies.pin
                )
            }
            .tint(AppColors.Money.warning)
        }
    }
}
