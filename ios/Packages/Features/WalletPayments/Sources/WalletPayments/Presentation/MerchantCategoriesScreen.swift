import Analytics
import Assets
import CoreUI
import SwiftUI
import WalletPaymentsApi

/// Settings › Apple Pay › Merchants (Penpot page "Apple Pay", boards "Merchants / Light|Dark" and "Merchants / Light|Dark — Empty").
///
/// Merchants by name, each with the category its Apple Pay payments get ("No category" when that category was
/// deleted). A row opens the category picker; swiping removes the merchant.
struct MerchantCategoriesScreen: View {
    // MARK: - Constructors

    init(viewModel: MerchantCategoriesViewModel) {
        _viewModel = ObservedObject(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        content
            .background(AppColors.Background.sheet)
            .navigationTitle(Strings.WalletPayments.merchantsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toast($viewModel.toast)
            .task {
                viewModel.start()
            }
            .trackScreen(.applePayMerchants)
    }

    @ViewBuilder private var content: some View {
        if !viewModel.hasLoaded {
            LoadingView(message: Strings.Common.loading)
        } else if viewModel.isEmpty {
            EmptyStateView(
                title: Strings.WalletPayments.merchantsEmptyTitle,
                message: Strings.WalletPayments.merchantsEmptyMessage,
                icon: Icons.WalletPayments.merchants
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.ApplePay.merchantsEmpty)
        } else {
            list
        }
    }

    private var list: some View {
        List {
            Section {
                ForEach(viewModel.rows) { row($0) }
            } footer: {
                Text(Strings.WalletPayments.merchantsFooter)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Spacing.betweenSections)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier(UITestIdentifiers.ApplePay.merchantsList)
    }

    // MARK: - Private Variables

    /// Owned by the router's host (it is also the picker's context), so observed here.
    @ObservedObject private var viewModel: MerchantCategoriesViewModel
    @Environment(\.actionHandler)
    private var actionHandler

    // MARK: - Constants

    private enum Constants {
        static let subtitleSpacing: CGFloat = 2
        static let verticalPadding: CGFloat = 10
        /// `CategoryIconView`'s small size, so "No category" lines up with the category icons.
        static let iconSize: CGFloat = 28
    }
}

// MARK: - Private Methods

private extension MerchantCategoriesScreen {
    func row(_ row: MerchantCategoryRow) -> some View {
        Button {
            actionHandler.handle(WalletPaymentsActions.changeMerchantCategory(merchantId: row.id, categoryId: row.categoryId))
        } label: {
            rowLabel(row)
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets())
        .listRowBackground(AppColors.Background.surfaceRaised)
        .accessibilityIdentifier(UITestIdentifiers.ApplePay.merchantRow(row.merchant))
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                Task { await viewModel.delete(row) }
            } label: {
                Text(Strings.Common.delete)
            }
            .accessibilityIdentifier(UITestIdentifiers.ApplePay.merchantSwipeDelete)
        }
    }

    func rowLabel(_ row: MerchantCategoryRow) -> some View {
        HStack(spacing: Spacing.sm) {
            icon(of: row)
            VStack(alignment: .leading, spacing: Constants.subtitleSpacing) {
                Text(row.merchant)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                    .lineLimit(1)
                Text(row.categoryName ?? Strings.WalletPayments.merchantNoCategory)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Spacing.xs)
            Image(icon: Icons.WalletPayments.disclosure, weight: .bold)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.Text.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Constants.verticalPadding)
        .frame(minHeight: Size.touchTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    func icon(of row: MerchantCategoryRow) -> some View {
        if let iconId = row.categoryIconId {
            CategoryIconView(iconId: iconId, size: .small, on: .raised)
                .accessibilityHidden(true)
        } else {
            Image(icon: Icons.WalletPayments.noCategory)
                .font(.subheadline)
                .foregroundStyle(AppColors.Text.secondary)
                .frame(width: Constants.iconSize, height: Constants.iconSize)
                .background(AppColors.Background.sheet, in: Circle())
                .accessibilityHidden(true)
        }
    }
}
