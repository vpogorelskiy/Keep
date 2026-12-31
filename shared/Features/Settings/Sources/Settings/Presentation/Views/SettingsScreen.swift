import Analytics
import AppLockApi
import Assets
import CoreUI
import CoreUtilities
import MonetizationApi
import SettingsApi
import StorageApi
import SwiftUI

/// The Settings sheet's root.
///
/// The header card (opens About), then cards for Manage, General, Data sharing, Transactions, Privacy and
/// About (Support Keep, Rate app), and Erase data at the bottom. Rows push their screens through
/// `SettingsActions`, which the app's router resolves inside the sheet.
public struct SettingsScreen: View {
    @State private var viewModel: SettingsViewModel

    @Environment(\.actionHandler) private var actionHandler
    @Environment(\.openURL)
    private var openURL

    @Environment(\.appInfo)
    private var appInfo

    @State private var showRestartAlert = false
    @State private var showEraseDataAlert = false
    @State private var showAddDefaultDataAlert = false
    @State private var showDateFormatPicker = false
    @State private var showFirstWeekdayPicker = false
    @State private var toast: Toast?
    @State private var failedAction: InPlaceAction?
    @State private var isShowingDonation = false

    @Environment(\.analyticsService)
    private var analytics: any AnalyticsService

    public init(viewModel: SettingsViewModel) {
        _viewModel = State(wrappedValue: viewModel)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                headerCard
                    .padding(.bottom, Spacing.md)
                manageSection
                generalSection
                dataSharingSection
                transactionsSection
                if viewModel.showsAppLock {
                    privacySection
                }
                aboutSection
                eraseDataCard

                // The developer tools are iOS packages.
                #if ALLOW_IAP_BYPASS && !os(Android)
                developerSection
                #endif
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .sheetBackground()
        .accessibilityIdentifier(UITestIdentifiers.Settings.list)
        .navigationTitle(Strings.Settings.title)
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(viewModel.currentTheme.colorScheme)
        .toast($toast)
        .donationSheet(isPresented: $isShowingDonation, source: .settings)
        .sheet(isPresented: $showDateFormatPicker) {
            dateFormatPicker
                .sheetEdgeBackground()
        }
        .sheet(isPresented: $showFirstWeekdayPicker) {
            firstWeekdayPicker
                .sheetEdgeBackground()
        }
        .onAppear {
            viewModel.refreshCloudSharingStatus()
            viewModel.refreshCurrencyValues()
            viewModel.refreshAppLock()
        }
        .task { await viewModel.start() }
        .task {
            // The passcode or Face ID may have changed in iOS Settings. While a pushed screen covers this
            // one, nothing is read: `onAppear` refreshes on return.
            for await _ in AppForeground.entries() {
                viewModel.refreshAppLock()
            }
        }
        .onChange(of: viewModel.showLanguageRestartAlert) { isShowing in
            if isShowing {
                showRestartAlert = true
                viewModel.showLanguageRestartAlert = false
            }
        }
        .alert(Strings.Settings.uiLanguageRestartTitle, isPresented: $showRestartAlert) {
            Button(Strings.Common.done) {}
        } message: {
            Text(Strings.Settings.uiLanguageRestartMessage)
        }
        .alert(Strings.Settings.eraseData, isPresented: $showEraseDataAlert) {
            Button(Strings.Common.cancel, role: .cancel) {}
            Button(Strings.Common.delete, role: .destructive) {
                analytics.track(.alertActionTapped(alertId: "erase_data", action: .delete))
                Task { await viewModel.eraseAllData() }
            }
        } message: {
            Text(Strings.Settings.eraseDataMessage)
        }
        .alert(Strings.Settings.addDefaultDataAlertTitle, isPresented: $showAddDefaultDataAlert) {
            Button(Strings.Common.cancel, role: .cancel) {}
            Button(Strings.Common.ok) {
                analytics.track(.alertActionTapped(alertId: "add_default_data", action: .confirm))
                Task {
                    handle(await viewModel.addDefaultData(), action: .addDefaultData)
                }
            }
        } message: {
            Text(Strings.Settings.addDefaultDataAlertMessage)
        }
        .alert(
            failedAction?.title ?? "",
            isPresented: Binding(
                get: { failedAction != nil },
                set: { if !$0 { failedAction = nil } }
            ),
            presenting: failedAction
        ) { _ in
            Button(Strings.Common.ok) {}
        } message: { _ in
            Text(Strings.Settings.actionFailedMessage)
        }
        .trackScreen(.settings)
    }

    // MARK: - Sections

    private var manageSection: some View {
        section(Strings.Settings.sectionManage) {
            row(
                Strings.Settings.accounts,
                icon: Icons.Settings.accounts,
                identifier: UITestIdentifiers.Settings.accountsRow,
                isLast: false
            ) {
                actionHandler.handle(SettingsActions.openAccounts)
            }
            row(
                Strings.Settings.categories,
                icon: Icons.Settings.categories,
                identifier: UITestIdentifiers.Settings.categoriesRow,
                isLast: false
            ) {
                actionHandler.handle(SettingsActions.openCategories)
            }
            row(
                Strings.Settings.currencies,
                value: String(viewModel.pinnedCurrenciesCount),
                icon: Icons.Settings.currencies,
                identifier: UITestIdentifiers.Settings.currenciesRow,
                isLast: false
            ) {
                actionHandler.handle(SettingsActions.openCurrencies)
            }
            row(
                Strings.Settings.tags,
                value: viewModel.tagCount.map(String.init),
                icon: Icons.Settings.tags,
                identifier: UITestIdentifiers.Settings.tagsRow,
                isLast: false
            ) {
                actionHandler.handle(SettingsActions.openTags)
            }
            row(
                Strings.Settings.recurring,
                value: viewModel.recurringRuleCount.map(String.init),
                icon: Icons.Settings.recurring,
                identifier: UITestIdentifiers.Settings.recurringRow
            ) {
                actionHandler.handle(SettingsActions.openRecurring)
            }
        }
    }

    private var generalSection: some View {
        section(Strings.Settings.sectionGeneral) {
            row(Strings.Settings.theme, value: themeLabel(for: viewModel.currentTheme),
                icon: Icons.Settings.appearance,
                identifier: UITestIdentifiers.Settings.themeRow, isLast: false) {
                actionHandler.handle(SettingsActions.selectTheme)
            }
            row(Strings.Settings.defaultCurrency, value: viewModel.defaultCurrencyId,
                icon: Icons.Settings.defaultCurrency,
                identifier: UITestIdentifiers.Settings.defaultCurrencyRow, isLast: false) {
                actionHandler.handle(SettingsActions.selectDefaultCurrency)
            }
            row(Strings.Settings.dateFormat, value: viewModel.dateFormatPreview(viewModel.currentDateFormat),
                icon: Icons.Settings.dateFormat,
                identifier: UITestIdentifiers.Settings.dateFormatRow, isLast: false) {
                showDateFormatPicker = true
            }
            row(
                Strings.Settings.firstWeekday,
                value: viewModel.firstWeekdayValue,
                icon: Icons.Settings.firstWeekday,
                identifier: UITestIdentifiers.Settings.firstWeekdayRow,
                isLast: false
            ) {
                showFirstWeekdayPicker = true
            }
            row(
                Strings.Settings.appLanguage,
                value: viewModel.currentUILanguageLabel,
                icon: Icons.Settings.appLanguage,
                identifier: UITestIdentifiers.Settings.appLanguageRow,
                isLast: !viewModel.showsVoiceLanguage
            ) {
                actionHandler.handle(SettingsActions.selectUILanguage)
            }
            if viewModel.showsVoiceLanguage {
                row(
                    Strings.Settings.voiceInputLanguage,
                    value: viewModel.voiceRecognitionLanguageLabel,
                    icon: Icons.Settings.voiceLanguage,
                    identifier: UITestIdentifiers.Settings.voiceLanguageRow
                ) {
                    actionHandler.handle(SettingsActions.selectVoiceLanguage)
                }
            }
        }
    }

    /// App lock (free): a toggle, the delay once it's on, and a footnote. Without a device passcode
    /// the toggle is disabled and the footnote says why.
    private var privacySection: some View {
        let isAvailable = viewModel.appLock.availability != .unavailable
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(Strings.Settings.sectionPrivacy)
            VStack(spacing: 0) {
                FormToggleRow(
                    Strings.Settings.appLock,
                    icon: appLockIcon(for: viewModel.appLock.availability),
                    isOn: Binding(
                        get: { viewModel.appLock.isEnabled },
                        set: { isOn in Task { await viewModel.setAppLockEnabled(isOn) } }
                    ),
                    showsSeparator: viewModel.appLock.isEnabled
                )
                .disabled(!isAvailable)
                .opacity(isAvailable ? 1 : Constants.disabledOpacity)
                .accessibilityIdentifier(UITestIdentifiers.Settings.appLockToggle)
                if viewModel.appLock.isEnabled {
                    row(
                        Strings.Settings.appLockRequire,
                        value: AppLockDelay.title(viewModel.appLock.delay),
                        icon: Icons.AppLock.delay,
                        identifier: UITestIdentifiers.Settings.appLockDelayRow
                    ) {
                        actionHandler.handle(SettingsActions.selectAppLockDelay)
                    }
                }
            }
            .cardBackground(.raised)
            Text(appLockFootnote(for: viewModel.appLock.availability))
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
                .padding(.horizontal, Spacing.md)
                .accessibilityIdentifier(UITestIdentifiers.Settings.appLockFootnote)
        }
        .padding(.bottom, Spacing.md)
    }

    private var dataSharingSection: some View {
        section(Strings.Settings.sectionDataSharing) {
            row(
                Strings.Settings.sharedAccess,
                value: viewModel.sharedAccessValue,
                icon: Icons.Settings.sharedAccess,
                identifier: UITestIdentifiers.Settings.sharingRow,
                isLast: false
            ) {
                actionHandler.handle(SettingsActions.openSharing)
            }
            row(
                Strings.Settings.exportTransactions,
                icon: Icons.Settings.exportCSV,
                identifier: UITestIdentifiers.Settings.exportCSVRow,
                isLast: false
            ) {
                actionHandler.handle(SettingsActions.exportCSV)
            }
            row(
                Strings.Settings.importTransactions,
                icon: Icons.Settings.importCSV,
                identifier: UITestIdentifiers.Settings.importCSVRow
            ) {
                actionHandler.handle(SettingsActions.importCSV)
            }
        }
    }

    /// In-place actions: no chevron; a toast confirms the result.
    private var transactionsSection: some View {
        section(Strings.Settings.sectionTransactions) {
            Button {
                showAddDefaultDataAlert = true
            } label: {
                FormRow(
                    Strings.Settings.addDefaultData,
                    icon: Icons.Settings.addDefaultData,
                    accessory: .none,
                    showsSeparator: viewModel.showsApplePay
                )
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isAddingDefaultData)
            .accessibilityIdentifier(UITestIdentifiers.Settings.addDefaultDataRow)
            if viewModel.showsApplePay {
                row(
                    Strings.Settings.applePay,
                    icon: Icons.WalletPayments.settingsRow,
                    identifier: UITestIdentifiers.Settings.applePayRow
                ) {
                    actionHandler.handle(SettingsActions.openApplePay)
                }
            }
        }
    }

    /// The app's icon, name and version with build (Penpot "Settings - Free"); opens About.
    private var headerCard: some View {
        Button {
            actionHandler.handle(SettingsActions.openAbout)
        } label: {
            // Spacing per gap: the stack's own spacing would also go around the Spacer and squeeze the text.
            HStack(spacing: 0) {
                if let icon = appInfo.icon {
                    icon
                        .resizable()
                        .scaledToFit()
                        .frame(width: Constants.appIconSize, height: Constants.appIconSize)
                        .clipShape(appIconShape)
                        .overlay(appIconShape.stroke(AppColors.separator, lineWidth: Constants.appIconOutlineWidth))
                        .padding(.trailing, Spacing.md)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: Constants.headerTextSpacing) {
                    Text(appInfo.name)
                        .font(AppFonts.headline)
                        .foregroundStyle(AppColors.Text.primary)
                    Text(String(format: Strings.Settings.versionFormat, appInfo.version))
                        .font(AppFonts.footnote)
                        .foregroundStyle(AppColors.Text.secondary)
                }
                Spacer(minLength: Spacing.xs)
                Image(icon: Icons.DesignSystem.chevronRight, weight: .bold)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.Text.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(Spacing.md)
            .contentShape(Rectangle())
            .cardBackground(.raised)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(UITestIdentifiers.Settings.headerCard)
    }

    /// Support Keep opens the donation sheet over Settings (ADR 0045), and is hidden when the build has tips off.
    ///
    /// Rate app the App Store's write-a-review page, which always opens (`requestReview()` is limited to
    /// three a year).
    private var aboutSection: some View {
        section(Strings.Settings.sectionAbout) {
            SupportKeepEntry {
                Button {
                    isShowingDonation = true
                } label: {
                    FormRow(
                        Strings.Settings.supportApp,
                        icon: Icons.Settings.supportApp,
                        accessory: .none,
                        showsSeparator: true
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(UITestIdentifiers.Settings.supportAppRow)
            }

            Button {
                openWriteReview()
            } label: {
                FormRow(Strings.Settings.rateApp, icon: Icons.Settings.rateApp, accessory: .external)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.Settings.rateAppRow)
        }
    }

    private var eraseDataCard: some View {
        Button {
            showEraseDataAlert = true
        } label: {
            Text(Strings.Settings.eraseData)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Money.negative)
                .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
                .contentShape(Rectangle())
                .cardBackground(.raised)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isErasingData)
        .accessibilityIdentifier(UITestIdentifiers.Settings.eraseDataRow)
    }

    // MARK: - In-place actions

    /// Success: a confirming toast. Failure: an alert, since the data didn't change.
    private func handle(_ result: SettingsActionResult, action: InPlaceAction) {
        switch result {
        case .succeeded:
            toast = Toast(message: action.successMessage, icon: Icons.Settings.toastDone)
        case .failed:
            failedAction = action
        case .skipped:
            break
        }
    }

    // MARK: - Building blocks

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(title)
            VStack(spacing: 0) {
                content()
            }
            .cardBackground(.raised)
        }
        .padding(.bottom, Spacing.md)
    }

    /// A navigation row: icon, title, optional value and a chevron.
    private func row(
        _ title: String,
        value: String? = nil,
        icon: String,
        identifier: String,
        isLast: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            FormRow(title, value: value, icon: icon, showsSeparator: !isLast)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private var dateFormatPicker: some View {
        NavigationStack {
            SettingsOptionPickerView(
                title: Strings.Settings.dateFormat,
                options: AppDateFormat.allCases,
                selected: viewModel.currentDateFormat,
                optionTitle: { viewModel.dateFormatPreview($0) },
                optionSubtitle: { dateFormatCaption(for: $0) },
                optionIdentifier: { UITestIdentifiers.Settings.dateFormatOption($0.id) }
            ) { format in
                viewModel.selectDateFormat(format)
                showDateFormatPicker = false
            }
            .accessibilityIdentifier(UITestIdentifiers.Settings.dateFormatPicker)
        }
        .sheetDetents([.fraction(Constants.dateFormatSheetFraction), .large], androidDetent: .large)
        .preferredColorScheme(viewModel.currentTheme.colorScheme)
    }

    private var firstWeekdayPicker: some View {
        NavigationStack {
            SettingsOptionPickerView(
                title: Strings.Settings.firstWeekday,
                options: viewModel.firstWeekdayOptions,
                selected: viewModel.currentFirstWeekday,
                optionTitle: { viewModel.firstWeekdayTitle($0) },
                optionSubtitle: { viewModel.firstWeekdaySubtitle($0) },
                optionIdentifier: { UITestIdentifiers.Settings.firstWeekdayOption($0.rawValue) },
                onSelect: { firstWeekday in
                    viewModel.selectFirstWeekday(firstWeekday)
                    showFirstWeekdayPicker = false
                }
            )
            .accessibilityIdentifier(UITestIdentifiers.Settings.firstWeekdayPicker)
        }
        .sheetDetents([.fraction(Constants.dateFormatSheetFraction), .large], androidDetent: .large)
        .preferredColorScheme(viewModel.currentTheme.colorScheme)
    }

    // MARK: - Developer section (compiled only in ALLOW_IAP_BYPASS builds)

    #if ALLOW_IAP_BYPASS && !os(Android)
    private var developerSection: some View {
        section(Constants.developerSectionTitle) {
            Button {
                actionHandler.handle(SettingsActions.openAddTransactions)
            } label: {
                FormRow("Add Transactions")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.row)

            Button {
                actionHandler.handle(SettingsActions.openDocumentRecoveryTools)
            } label: {
                FormRow("Space File Recovery")
            }
            .buttonStyle(.plain)

            Button {
                actionHandler.handle(SettingsActions.openDataStoreInspector)
            } label: {
                FormRow("Data Store Inspector")
            }
            .buttonStyle(.plain)

            Button {
                viewModel.previewTipsOnNextTrigger()
            } label: {
                FormRow(
                    Constants.previewTipsTitle,
                    value: viewModel.isTipPreviewRequested ? Constants.previewTipsRequestedValue : nil,
                    accessory: .none
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.Settings.previewTipsRow)
            .accessibilityHint(Constants.previewTipsHint)

            #if DEBUG
            NavigationLink {
                DesignSystemGalleryView()
            } label: {
                FormRow("Design system gallery")
            }
            .buttonStyle(.plain)
            #endif
        }
    }
    #endif

    private let appIconShape = RoundedRectangle(cornerRadius: Constants.appIconCornerRadius, style: .continuous)

    private enum Constants {
        static let appIconSize: CGFloat = 52
        /// The iOS home-screen icon mask: about 22% of the side.
        static let appIconCornerRadius: CGFloat = 12
        static let appIconOutlineWidth: CGFloat = 1
        static let headerTextSpacing: CGFloat = 2
        /// Tall enough to show all date format options without scrolling.
        static let dateFormatSheetFraction: CGFloat = 0.72
        /// The App lock row while the device can't use it (no passcode), as SwiftUI's `.disabled`.
        static let disabledOpacity: Double = 0.4
        // Apple's product names stay as they are in every language.
        static let faceID = "Face ID"
        static let touchID = "Touch ID"
        static let opticID = "Optic ID"
        /// Developer builds only, like the rows of that section.
        static let developerSectionTitle = "Developer"
        static let previewTipsTitle = "Preview Tips"
        static let previewTipsRequestedValue = "On next trigger"
        static let previewTipsHint = "Split a receipt shows when Add Transaction opens; Hold + to speak after the next save."
    }
}

/// The in-place Settings actions that confirm with a toast or report a failure.
private enum InPlaceAction: Identifiable {
    case addDefaultData

    var id: Self { self }

    var title: String {
        switch self {
        case .addDefaultData: Strings.Settings.addDefaultDataFailedTitle
        }
    }

    var successMessage: String {
        switch self {
        case .addDefaultData: Strings.Settings.defaultDataAddedToast
        }
    }
}

// MARK: - Private Methods

private extension SettingsScreen {
    func openWriteReview() {
        openURL(AppLinks.writeReview) { accepted in
            if !accepted {
                Logger.shared.error("Settings: the store's review page didn't open")
            }
        }
    }

    func appLockIcon(for availability: AppLockAvailability) -> String {
        switch availability.method {
        case .faceID, .face: Icons.AppLock.faceID
        case .touchID, .fingerprint, .biometrics: Icons.AppLock.touchID
        case .opticID: Icons.AppLock.opticID
        case .passcode, nil: Icons.AppLock.passcode
        }
    }

    func appLockFootnote(for availability: AppLockAvailability) -> String {
        switch availability.method {
        case .faceID: String(format: Strings.Settings.appLockFootnoteFormat, Constants.faceID)
        case .touchID: String(format: Strings.Settings.appLockFootnoteFormat, Constants.touchID)
        case .opticID: String(format: Strings.Settings.appLockFootnoteFormat, Constants.opticID)
        case .fingerprint: Strings.Settings.appLockFootnoteFingerprint
        case .face: Strings.Settings.appLockFootnoteFace
        case .biometrics: Strings.Settings.appLockFootnoteBiometrics
        case .passcode: Strings.Settings.appLockFootnotePasscode
        case nil: Strings.Settings.appLockUnavailable
        }
    }
}

private extension CloudSharingStatus {
    var isEnabled: Bool {
        if case .enabled = self { return true }
        return false
    }
}

private func dateFormatCaption(for format: AppDateFormat) -> String {
    switch format {
    case .systemFull:      return Strings.Settings.dateFormatSystemFull
    case .systemShort:     return Strings.Settings.dateFormatSystemShort
    case .monthDayText:    return Strings.Settings.dateFormatMonthDayText
    case .dayMonthNumeric: return Strings.Settings.dateFormatDayMonthNumeric
    case .monthDayNumeric: return Strings.Settings.dateFormatMonthDayNumeric
    case .iso:             return Strings.Settings.dateFormatISO
    }
}

private func themeLabel(for scheme: AppColorScheme) -> String {
    switch scheme {
    case .system: return Strings.Settings.themeSystem
    case .light:  return Strings.Settings.themeLight
    case .dark:   return Strings.Settings.themeDark
    }
}
