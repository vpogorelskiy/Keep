import Assets
import CoreUI
import IconPickerApi
import Icons
import SwiftUI

/// "Choose Icon" sheet for categories and accounts (Penpot "Icon Picker / Light|Dark", "— Selected",
/// "— Search").
///
/// The preview card and search field stay at the top, with the section chips under them unless a search
/// is active. Only the grid scrolls: Suggested (from the name), Recently used, then the catalogue
/// sections, or one ranked grid while searching. Tapping a tile selects it and updates the preview;
/// ✓ applies, ✕ discards.
/// Present it with `.sheet`; it sets its own detent and background.
struct IconPickerSheet: View {
    // MARK: - Constructors

    init(
        request: IconPickerRequest,
        suggester: IconSuggester,
        onConfirm: @escaping (String) -> Void,
        onClose: @escaping () -> Void
    ) {
        _viewModel = StateObject(wrappedValue: IconPickerViewModel(request: request, suggester: suggester))
        self.onConfirm = onConfirm
        self.onClose = onClose
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: Spacing.md) {
                header
                VStack(spacing: Spacing.sm) {
                    previewCard
                    InlineSearchField(
                        text: $viewModel.searchText,
                        placeholder: Strings.IconPicker.searchPlaceholder,
                        clearLabel: Strings.IconPicker.searchClear,
                        fieldAccessibilityIdentifier: UITestIdentifiers.IconPicker.searchField
                    )
                    if !viewModel.isSearching {
                        chips(proxy: proxy)
                    }
                }
                .padding(.horizontal, Spacing.md)
                grid
            }
            .padding(.top, Spacing.sm)
            .onAppear {
                viewModel.load()
                scrollToCurrentIcon(proxy: proxy)
            }
        }
        .background(AppColors.Background.sheet.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.IconPicker.sheet)
    }

    private var header: some View {
        HStack {
            GlassIconButton(systemName: Icons.DesignSystem.close, accessibilityLabel: Strings.Common.close, action: onClose)
                .accessibilityIdentifier(UITestIdentifiers.IconPicker.closeButton)
            Spacer()
            ConfirmButton(accessibilityLabel: Strings.Common.done, isEnabled: viewModel.isConfirmEnabled) {
                onConfirm(viewModel.selectedIconId)
            }
            .accessibilityIdentifier(UITestIdentifiers.IconPicker.confirmButton)
        }
        .overlay {
            Text(Strings.IconPicker.title)
                .font(AppFonts.headline)
                .foregroundStyle(AppColors.Text.primary)
                .lineLimit(1)
                .padding(.horizontal, Size.touchTarget + Spacing.xs)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, Spacing.md)
    }

    private var previewCard: some View {
        HStack(spacing: Spacing.sm) {
            CatalogOrSystemIcon(iconId: viewModel.selectedIconId)
                .frame(width: Constants.previewIconSize, height: Constants.previewIconSize)
                .frame(width: Size.touchTarget, height: Size.touchTarget)
                .background(AppColors.Background.iconContainer, in: Circle())
            VStack(alignment: .leading, spacing: Constants.previewTextSpacing) {
                Text(viewModel.previewName)
                    .font(AppFonts.bodyEmphasized)
                    .foregroundStyle(AppColors.Text.primary)
                    .lineLimit(1)
                if let subtitle = viewModel.request.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(AppFonts.footnote)
                        .foregroundStyle(AppColors.Text.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.sm)
        .frame(minHeight: Constants.previewHeight)
        .cardBackground(.raised)
        .accessibilityElement(children: .combine)
        .accessibilityValue(viewModel.iconName(for: viewModel.selectedIconId))
        .accessibilityIdentifier(UITestIdentifiers.IconPicker.preview)
    }

    private var grid: some View {
        ScrollView {
            Group {
                if viewModel.isSearching {
                    LazyVStack(alignment: .leading, spacing: Spacing.sm) {
                        searchContent
                    }
                } else {
                    // Not lazy: a lazy stack only estimates rows it hasn't built, so a jump to a far
                    // section lands in the wrong place. The catalogue is small enough to build at once.
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        sectionsContent
                    }
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.xxs)
            .padding(.bottom, Spacing.lg)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    @ViewBuilder private var searchContent: some View {
        if viewModel.searchResultCount == 0 {
            Text(Strings.IconPicker.noResults(viewModel.trimmedSearchText))
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, Spacing.xl)
                .accessibilityIdentifier(UITestIdentifiers.IconPicker.emptyState)
        } else {
            SectionHeader(Strings.IconPicker.results(viewModel.searchResultCount))
                .accessibilityIdentifier(UITestIdentifiers.IconPicker.resultsHeader)
            ForEach(viewModel.searchResults) { row in
                tileRow(row)
            }
        }
    }

    private var sectionsContent: some View {
        ForEach(viewModel.sections) { section in
            SectionHeader(section.title)
                .padding(.top, section.kind == viewModel.sections.first?.kind ? 0 : Spacing.xs)
                .accessibilityIdentifier(UITestIdentifiers.IconPicker.sectionPrefix + sectionIdentifier(for: section.kind))
                .id(headerScrollId(for: section.kind))
            ForEach(section.rows) { row in
                tileRow(row)
            }
        }
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: IconPickerViewModel
    private let onConfirm: (String) -> Void
    private let onClose: () -> Void

    // MARK: - Constants

    private enum Constants {
        static let previewHeight: CGFloat = 64
        static let previewIconSize: CGFloat = 28
        static let previewTextSpacing: CGFloat = 2
        static let headerScrollIdPrefix = "header-"
        static let chipScrollIdPrefix = "chip-"
    }
}

// MARK: - Private Methods

private extension IconPickerSheet {
    func chips(proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.xs) {
                ForEach(viewModel.chipSections) { section in
                    ChipButton(section.title, isSelected: viewModel.activeChip == section.kind, on: .raised) {
                        viewModel.activateChip(section.kind)
                        withAnimation {
                            proxy.scrollTo(headerScrollId(for: section.kind), anchor: .top)
                            proxy.scrollTo(chipScrollId(for: section.kind), anchor: .center)
                        }
                    }
                    .accessibilityIdentifier(UITestIdentifiers.IconPicker.chipPrefix + sectionIdentifier(for: section.kind))
                    .id(chipScrollId(for: section.kind))
                }
            }
            .padding(.horizontal, Spacing.md)
        }
        .padding(.horizontal, -Spacing.md)
    }

    func tileRow(_ row: IconPickerViewModel.Row) -> some View {
        HStack(spacing: Spacing.sm) {
            ForEach(row.iconIds, id: \.self) { iconId in
                IconTile(
                    iconId: iconId,
                    name: viewModel.iconName(for: iconId),
                    isSelected: viewModel.selectedIconId == iconId
                ) {
                    viewModel.select(iconId)
                }
            }
            ForEach(row.iconIds.count..<IconPickerViewModel.columns, id: \.self) { _ in
                Color.clear
                    .frame(maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fit)
                    .accessibilityHidden(true)
            }
        }
        .id(row.id)
    }

    func sectionIdentifier(for kind: IconPickerViewModel.Section.Kind) -> String {
        switch kind {
        case .suggested: IconPickerViewModel.SectionIdentifier.suggested
        case .recentlyUsed: IconPickerViewModel.SectionIdentifier.recentlyUsed
        case .catalog(let section): section.rawValue
        }
    }

    /// Chips and section headers need different ids: `scrollTo` acts on whatever matches.
    func headerScrollId(for kind: IconPickerViewModel.Section.Kind) -> String {
        Constants.headerScrollIdPrefix + sectionIdentifier(for: kind)
    }

    func chipScrollId(for kind: IconPickerViewModel.Section.Kind) -> String {
        Constants.chipScrollIdPrefix + sectionIdentifier(for: kind)
    }

    func scrollToCurrentIcon(proxy: ScrollViewProxy) {
        guard let target = viewModel.initialScrollTarget else { return }
        // Wait one run loop so the stack has laid out its rows before scrolling.
        DispatchQueue.main.async {
            proxy.scrollTo(target, anchor: .center)
        }
    }
}
