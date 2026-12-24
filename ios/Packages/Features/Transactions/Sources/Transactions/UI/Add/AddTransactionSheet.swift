import Analytics
import Assets
import CoreDomain
import CoreUI
import Icons
import RecurringApi
import SwiftUI
import TagsApi
import TransactionsApi

private enum VoiceOutlineConstants {
    static let visibleDuration: Duration = .milliseconds(1500)
    static let fadeDuration: TimeInterval = 0.6
}

/// The sheets the form presents: the favorite picker and Repeat.
private enum ActiveFormSheet: Identifiable {
    case favorites(FavoriteSelectionSheetViewModel)
    /// The Repeat sheet (from Recurring), built when ↻ is tapped so it keeps its working copy.
    case repeatSettings(AnyView)

    var id: String {
        switch self {
        case .favorites: "favorites"
        case .repeatSettings: "repeatSettings"
        }
    }
}

/// Calm Native "Add transaction" sheet (Penpot "Add Transaction"), presented by the routers for adding,
/// editing, copying and splitting a transaction.
public struct AddTransactionSheet: View {
    // MARK: - Constructors

    public init(
        viewModel: AddTransactionSheetViewModel,
        tagsViewsFactory: any TagsViewsFactory,
        recurringViewsFactory: any RecurringViewsFactory,
        categoryPicker: any SplitCategoryPickerProviding
    ) {
        _viewModel = State(wrappedValue: viewModel)
        self.tagsViewsFactory = tagsViewsFactory
        self.recurringViewsFactory = recurringViewsFactory
        self.categoryPicker = categoryPicker
    }

    // MARK: - UI Structure

    public var body: some View {
        // The form as it is, or in a ScrollView when it is taller than the screen allows (iPhone SE):
        // `ViewThatFits` measures, so no screen size is hard-coded. A few points of overflow don't scroll.
        ViewThatFits(in: .vertical) {
            FitTolerance(tolerance: Constants.overflowTolerance) {
                formStack
            }
            ScrollView {
                formStack
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.sm)
        .background(AppColors.Background.sheet)
        .animation(.smooth, value: isSplit)
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .navigationTitle(isSplit ? Strings.Transactions.splitTitle : "")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: viewModel.loadFailureMessage) { _, message in
            guard let message else { return }
            toastPresenter(Toast(message: message, icon: Icons.Transactions.loadFailed))
            dismiss()
        }
        .onChange(of: isSplit) { _, isSplit in
            if isSplit {
                AccessibilityNotification.Announcement(Strings.Transactions.splitAnnouncement).post()
            }
        }
        .sheet(item: splitInputBinding) { inputState in
            SplitAmountSheet(
                state: inputState,
                categoryPicker: categoryPicker,
                onKey: { viewModel.split?.pressKey($0) },
                onSelectCategory: { viewModel.split?.selectCategory($0) },
                onConfirm: { viewModel.split?.confirmInput() },
                onClose: { viewModel.split?.cancelInput() }
            )
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                dateHeaderButton
                if let repeatButton = viewModel.repeatButton {
                    repeatHeaderButton(repeatButton)
                }
            }
        }
        .sheet(isPresented: $showTagsPicker) {
            tagsViewsFactory.buildTagsPickerSheet(
                selectedTags: Binding(
                    get: { viewModel.details.fields.tags },
                    set: { viewModel.details.setTags($0) }
                )
            )
        }
        .sheet(isPresented: $isDatePickerPresented) {
            datePickerSheet
        }
        .sheet(item: $activeFormSheet) { sheet in
            switch sheet {
            case .favorites(let favoriteSelectionViewModel):
                FavoriteSelectionSheet(viewModel: favoriteSelectionViewModel)
            case .repeatSettings(let repeatSheet):
                repeatSheet
            }
        }
        .alert(
            Strings.Common.error,
            isPresented: Binding(
                get: { viewModel.form.error != nil },
                set: { if !$0 { viewModel.form.dismissError() } }
            ),
            presenting: viewModel.form.error
        ) { _ in
            Button(Strings.Common.ok, role: .cancel) {}
        } message: { message in
            Text(message)
        }
        .alert(
            cardAccountPrompt.map {
                Strings.Transactions.cardAccountTitle(account: $0.accountName, card: $0.cardName)
            } ?? "",
            isPresented: Binding(
                get: { cardAccountPrompt != nil },
                set: { if !$0 { cardAccountPrompt = nil } }
            ),
            presenting: cardAccountPrompt
        ) { prompt in
            Button(Strings.Transactions.cardAccountAlwaysUse) {
                analytics.track(.alertActionTapped(alertId: Constants.cardAccountAlertId, action: .confirm))
                viewModel.useAccountForCard(prompt)
                askAboutMerchantOrDismiss()
            }
            Button(Strings.Transactions.cardAccountOnlyThisTime, role: .cancel) {
                analytics.track(.alertActionTapped(alertId: Constants.cardAccountAlertId, action: .cancel))
                askAboutMerchantOrDismiss()
            }
        } message: { prompt in
            Text(Strings.Transactions.cardAccountMessage(card: prompt.cardName, account: prompt.accountName))
        }
        .alert(
            merchantCategoryPrompt.map {
                Strings.Transactions.merchantCategoryTitle(category: $0.categoryName, merchant: $0.merchant)
            } ?? "",
            isPresented: Binding(
                get: { merchantCategoryPrompt != nil },
                set: { if !$0 { merchantCategoryPrompt = nil } }
            ),
            presenting: merchantCategoryPrompt
        ) { prompt in
            Button(Strings.Transactions.cardAccountAlwaysUse) {
                analytics.track(.alertActionTapped(alertId: Constants.merchantCategoryAlertId, action: .confirm))
                Task {
                    await viewModel.rememberCategoryForMerchant(prompt)
                    dismiss()
                }
            }
            Button(Strings.Transactions.cardAccountOnlyThisTime, role: .cancel) {
                analytics.track(.alertActionTapped(alertId: Constants.merchantCategoryAlertId, action: .cancel))
                dismiss()
            }
        } message: { prompt in
            Text(merchantCategoryMessage(for: prompt))
        }
        .overlayContent {
            if isNoteOverlayPresented {
                NoteInputOverlay(
                    initialNotes: viewModel.details.fields.notes,
                    onCommit: { notes in viewModel.details.update { $0.notes = notes } },
                    onClose: { isNoteOverlayPresented = false }
                )
            }
        }
        .trackScreen(.addTransaction)
        .task {
            await viewModel.start()
        }
        .task {
            await fadeVoiceOutlines()
        }
    }

    /// Inside the toolbar a plain button: the system toolbar draws the glass capsule.
    private var dateHeaderButton: some View {
        Button {
            isDatePickerPresented = true
        } label: {
            Text(viewModel.dateText)
                .font(AppFonts.headline)
                .foregroundStyle(AppColors.Text.primary)
                .voiceFilledOutline(isOutlined(.date), shape: Capsule(), inset: -Spacing.xs)
        }
        .accessibilityIdentifier(UITestIdentifiers.Transactions.dateButton)
    }

    private var datePickerSheet: some View {
        NavigationStack {
            DatePicker(
                Strings.Transactions.formDate,
                selection: Binding(get: { viewModel.details.fields.date }, set: { viewModel.setDate($0) }),
                displayedComponents: [.date]
            )
            .datePickerStyle(.graphical)
            .padding(.horizontal, Spacing.md)
            .navigationTitle(Strings.Transactions.formDate)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.Common.done) {
                        isDatePickerPresented = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var bottomBar: some View {
        HStack(spacing: Spacing.sm) {
            if !isSplit {
                favoriteButton
            }
            PrimaryActionButton(viewModel.form.saveTitle, isEnabled: viewModel.canSave && !isFinishing) {
                Task {
                    if await viewModel.save() {
                        // The save is over, so Save stays off while the questions are prepared, asked and
                        // answered: the form only closes or asks from here.
                        isFinishing = true
                        // The transaction is saved; its repeat or its favorite may not be.
                        if let message = viewModel.plain.afterSaveFailureMessage {
                            toastPresenter(Toast(message: message, icon: Icons.Transactions.loadFailed))
                        }
                        // A confirmed Apple Pay draft may ask about its card's account, then about its
                        // merchant's category.
                        pendingMerchantCategoryPrompt = await viewModel.merchantCategoryPromptAfterSave()
                        if let prompt = viewModel.cardAccountPromptAfterSave() {
                            cardAccountPrompt = prompt
                        } else {
                            askAboutMerchantOrDismiss()
                        }
                    }
                }
            }
            .accessibilityIdentifier(UITestIdentifiers.Transactions.saveButton)
        }
    }

    private var favoriteButton: some View {
        CircleIconButton(
            icon: viewModel.plain.state.isFavorite ? Icons.Transactions.favoriteFill : Icons.Transactions.favorite,
            accessibilityLabel: Strings.Transactions.formSelectFavorite,
            on: .raised
        ) {
            activeFormSheet = .favorites(viewModel.plain.makeFavoriteSelectionSheetViewModel())
        }
        .accessibilityIdentifier(UITestIdentifiers.Transactions.favoriteButton)
    }

    // MARK: - Private Variables

    @State private var viewModel: AddTransactionSheetViewModel
    @State private var showTagsPicker = false
    @State private var isDatePickerPresented = false
    @State private var isNoteOverlayPresented = false
    @State private var activeFormSheet: ActiveFormSheet?
    /// Set after a confirmed Apple Pay draft was saved with another account than its card's.
    @State private var cardAccountPrompt: CardAccountPrompt?
    /// Set after a confirmed Apple Pay draft was saved with a category its merchant doesn't get yet;
    /// asked after the card's question.
    @State private var pendingMerchantCategoryPrompt: MerchantCategoryPrompt?
    @State private var merchantCategoryPrompt: MerchantCategoryPrompt?
    /// Set once the transaction is saved.
    ///
    /// A second Save would save it again while the form waits for the merchant lookup or the Always Use
    /// write before it closes.
    @State private var isFinishing = false
    @State private var showsVoiceOutlines = true

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion
    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.toastPresenter)
    private var toastPresenter
    @Environment(\.analyticsService)
    private var analytics
    private let tagsViewsFactory: any TagsViewsFactory
    private let recurringViewsFactory: any RecurringViewsFactory
    private let categoryPicker: any SplitCategoryPickerProviding

    private var isSplit: Bool {
        viewModel.split != nil
    }

    /// The fields voice filled in, while the form still outlines them.
    private var outlinedFields: Set<AddTransactionPrefill.Field> {
        showsVoiceOutlines ? viewModel.mode.voiceFilledFields : []
    }

    /// The sheet for the split input in progress; dismissing it by swipe counts as Cancel.
    private var splitInputBinding: Binding<SplitInputViewState?> {
        Binding(
            get: { viewModel.split?.state.input },
            set: { if $0 == nil, viewModel.split?.state.input != nil { viewModel.split?.cancelInput() } }
        )
    }

    // MARK: - Constants

    private enum Constants {
        static let cardAccountAlertId = "wallet_card_account"
        static let merchantCategoryAlertId = "wallet_merchant_category"
        /// How far the form may overflow its space before it scrolls. The Transfer form has no spare
        /// height even on an iPhone 17; a few points of overflow, shared by top and bottom, go unnoticed.
        static let overflowTolerance: CGFloat = 8
    }
}

// MARK: - Private Methods

private extension AddTransactionSheet {
    /// The form's content under the header: the plain or the split form, then Save.
    var formStack: some View {
        VStack(spacing: Spacing.sm) {
            switch viewModel.content {
            case .plain(let plain):
                AddTransactionPlainForm(
                    viewModel: plain,
                    outlinedFields: outlinedFields,
                    onOpenTags: openTags,
                    onOpenNote: openNote
                )
            case .split(let split):
                AddTransactionSplitForm(
                    viewModel: split,
                    outlinedFields: outlinedFields,
                    onOpenTags: openTags,
                    onOpenNote: openNote
                )
                // A List has no height of its own; this keeps "does it fit" about the plain form.
                .frame(idealHeight: 0)
                .transition(.opacity)
            }
            bottomBar
        }
    }

    /// Shows the merchant's question if one is waiting, else closes the form.
    func askAboutMerchantOrDismiss() {
        guard let prompt = pendingMerchantCategoryPrompt else {
            dismiss()
            return
        }
        pendingMerchantCategoryPrompt = nil
        merchantCategoryPrompt = prompt
    }

    func merchantCategoryMessage(for prompt: MerchantCategoryPrompt) -> String {
        guard let current = prompt.currentCategoryName else {
            return Strings.Transactions.merchantCategoryMessageNew(merchant: prompt.merchant, category: prompt.categoryName)
        }
        return Strings.Transactions.merchantCategoryMessageChange(
            merchant: prompt.merchant,
            current: current,
            category: prompt.categoryName
        )
    }

    /// ↻ in the header: the symbol alone while off, accent-tinted with the frequency while on.
    func repeatHeaderButton(_ state: PlainFormState.RepeatButton) -> some View {
        Button {
            let start = viewModel.plain.repeatSheetStart
            activeFormSheet = .repeatSettings(
                recurringViewsFactory.buildRepeatSheet(
                    settings: start.settings,
                    startDate: start.startDate
                ) { settings in
                    viewModel.plain.applyRepeat(settings)
                }
            )
        } label: {
            HStack(spacing: Spacing.xxs) {
                Image(icon: Icons.Transactions.repeat)
                    .font(AppFonts.headline)
                if let title = state.title {
                    Text(title)
                        .font(AppFonts.headline)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(state.isOn ? AppColors.accent : AppColors.Text.primary)
        }
        .accessibilityLabel(Strings.Common.repeatTitle)
        .accessibilityValue(state.title ?? Strings.Transactions.repeatOff)
        .accessibilityIdentifier(UITestIdentifiers.Transactions.repeatButton)
    }

    func isOutlined(_ field: AddTransactionPrefill.Field) -> Bool {
        outlinedFields.contains(field)
    }

    /// The outlines point out what voice filled in, then get out of the way.
    func fadeVoiceOutlines() async {
        guard !viewModel.mode.voiceFilledFields.isEmpty,
              !CommandLine.arguments.contains(AppLaunchArguments.voiceHoldOutlines) else { return }
        try? await Task.sleep(for: VoiceOutlineConstants.visibleDuration)
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: VoiceOutlineConstants.fadeDuration)) {
            showsVoiceOutlines = false
        }
    }

    func openTags() {
        showTagsPicker = true
    }

    func openNote() {
        isNoteOverlayPresented = true
    }
}
