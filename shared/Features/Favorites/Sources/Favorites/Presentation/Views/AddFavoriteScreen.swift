import Analytics
import Assets
import CoreDomain
import CoreUI
import FavoritesApi
import SwiftUI
import TagsApi

/// The Add and Edit Favorite form (Penpot "Add Favorite", "Edit Favorite").
///
/// It uses the Add Transaction layout, with the name first (it's the tile title) and an amount that may stay
/// empty ("Any amount").
public struct AddFavoriteScreen: View {
    // MARK: - Constructors

    public init(
        viewModel: AddFavoriteViewModel,
        tagsViewsFactory: any TagsViewsFactory
    ) {
        _viewModel = State(initialValue: viewModel)
        self.tagsViewsFactory = tagsViewsFactory
    }

    // MARK: - UI Structure

    public var body: some View {
        VStack(spacing: Spacing.sm) {
            typePicker
            nameField
            amountSection
            if viewModel.type != .transfer {
                categoryButton
            }
            tagsRow
            KeypadView(
                decimalSeparator: AmountInputBuffer.decimalSeparator,
                deleteLabel: Strings.Common.delete
            ) { key in
                viewModel.pressKey(key)
            }
            .hiddenBehindKeyboard()
            bottomBar
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.sm)
        .background(AppColors.Background.sheet)
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.observe()
        }
        .sheet(isPresented: $showTagsPicker) {
            tagsViewsFactory.buildTagsPickerSheet(selectedTags: $viewModel.tags)
                .sheetEdgeBackground()
        }
        .confirmationDialog(
            Strings.Favorites.deleteTitle,
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button(Strings.Favorites.deleteAction, role: .destructive) {
                analytics.track(.alertActionTapped(alertId: Constants.deleteAlertId, action: .delete))
                Task {
                    if await viewModel.deleteFavorite() {
                        dismiss()
                    }
                }
            }
        } message: {
            Text(Strings.Favorites.deleteMessage)
        }
        .alert(
            Strings.Common.error,
            isPresented: Binding(
                get: { viewModel.error != nil },
                set: { if !$0 { viewModel.dismissError() } }
            ),
            presenting: viewModel.error
        ) { _ in
            Button(Strings.Common.ok, role: .cancel) {}
        } message: { message in
            Text(message)
        }
        .trackScreen(viewModel.isEditing ? .editFavorite : .addFavorite)
    }

    private var typePicker: some View {
        CapsuleSegmentedControl(
            selection: $viewModel.type,
            segments: TransactionType.allCases.map { .init($0, title: Strings.Common.typeName($0.rawValue)) }
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Favorites.typeSegment)
    }

    private var nameField: some View {
        TextField(Strings.Favorites.namePlaceholder, text: $viewModel.description)
            .font(AppFonts.body)
            .plainTextField()
            .submitLabel(.done)
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: Size.touchTarget)
            .background(
                AppColors.Background.surfaceRaised,
                in: RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
            )
            .accessibilityIdentifier(UITestIdentifiers.Favorites.descriptionField)
    }

    @ViewBuilder private var amountSection: some View {
        if viewModel.type == .transfer {
            VStack(spacing: Spacing.xs) {
                amountCard
                destinationCard
            }
        } else {
            amountCard
        }
    }

    /// The source account and the amount, on the raised surface (it takes the keypad's input).
    private var amountCard: some View {
        VStack(spacing: Spacing.sm) {
            AccountPill(
                row: viewModel.fromAccountRowViewModel.state,
                fill: AppColors.Background.sheet,
                accessibilityIdentifier: UITestIdentifiers.Favorites.accountRow
            ) {
                actionHandler.handle(AddFavoriteActions.selectFromAccount)
            }
            Spacer(minLength: 0)
            amountValue
            Spacer(minLength: 0)
        }
        .padding(Spacing.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cardBackground(.raised)
    }

    @ViewBuilder private var amountValue: some View {
        if viewModel.hasAmount {
            VStack(spacing: Spacing.sm) {
                AmountValueView(
                    value: viewModel.amount,
                    currency: viewModel.fromCurrencyCode,
                    isCompact: viewModel.type == .transfer
                )
                .accessibilityIdentifier(UITestIdentifiers.Favorites.amountValue)
                Button(Strings.Favorites.clearAmount) {
                    viewModel.clearAmount()
                }
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
                .padding(.horizontal, Spacing.md)
                .frame(minHeight: Constants.clearButtonHeight)
                .background(AppColors.Control.track, in: Capsule())
                .buttonStyle(.plain)
                .accessibilityIdentifier(UITestIdentifiers.Favorites.clearAmountButton)
            }
        } else {
            VStack(spacing: Spacing.xs) {
                Text(Strings.Common.anyAmount)
                    .foregroundStyle(AppColors.Text.tertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(Constants.minimumScale)
                    .amountHeroFont()
                    // Shrinks for the width only: SkipUI keeps the size a squeezed sheet once gave it.
                    .keepsHeightInSheet()
                    .accessibilityIdentifier(UITestIdentifiers.Favorites.amountValue)
                Text(Strings.Favorites.amountHint)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    /// A transfer's destination account. Favorites store one amount (the source's), so the
    /// destination has only its account button.
    private var destinationCard: some View {
        AccountPill(
            row: viewModel.toAccountRowViewModel.state,
            fill: AppColors.Background.surfaceRaised,
            accessibilityIdentifier: UITestIdentifiers.Favorites.toAccountRow
        ) {
            actionHandler.handle(AddFavoriteActions.selectToAccount)
        }
    }

    private var categoryButton: some View {
        SelectionButton(
            row: viewModel.categoryRowViewModel.state,
            accessibilityIdentifier: UITestIdentifiers.Favorites.categoryRow,
            clear: SelectionButton.Clear(label: Strings.Common.clear) { viewModel.setCategory(categoryId: nil) }
        ) {
            actionHandler.handle(AddFavoriteActions.selectCategory)
        }
    }

    private var tagsRow: some View {
        TagChipsRow(
            tags: viewModel.tagChips,
            pickerLabel: Strings.Common.formTags,
            pickerAccessibilityIdentifier: UITestIdentifiers.Favorites.tagsAddButton,
            rowAccessibilityIdentifier: UITestIdentifiers.Favorites.tagsRow,
            onOpenPicker: { showTagsPicker = true },
            onToggle: { viewModel.toggleTag($0) }
        )
    }

    private var bottomBar: some View {
        HStack(spacing: Spacing.sm) {
            if viewModel.isEditing {
                CircleIconButton(
                    icon: Icons.Favorites.delete,
                    accessibilityLabel: Strings.Favorites.deleteAction,
                    on: .raised,
                    tint: AppColors.Money.negative
                ) {
                    showDeleteConfirmation = true
                }
                .accessibilityIdentifier(UITestIdentifiers.Favorites.deleteFavoriteButton)
            }
            PrimaryActionButton(
                viewModel.isEditing ? Strings.Favorites.saveChanges : Strings.Favorites.saveNew,
                isEnabled: viewModel.isFormValid && !viewModel.isLoading
            ) {
                Task {
                    if await viewModel.saveFavorite() {
                        dismiss()
                    }
                }
            }
            .accessibilityIdentifier(UITestIdentifiers.Favorites.saveButton)
        }
    }

    // MARK: - Private Variables

    @State private var viewModel: AddFavoriteViewModel
    @State private var showTagsPicker = false
    @State private var showDeleteConfirmation = false

    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.analyticsService)
    private var analytics: any AnalyticsService
    private let tagsViewsFactory: any TagsViewsFactory

    // MARK: - Constants

    private enum Constants {
        static let deleteAlertId = "delete_favorite"
        static let clearButtonHeight: CGFloat = 30
        static let minimumScale: CGFloat = 0.5
    }
}
