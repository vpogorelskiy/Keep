import Analytics
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import RecurringApi
import SwiftUI

/// The cards of the Repeat sheet (Penpot "Recurring Transactions").
///
/// Shared with the rule form, in this order (Create as first: the sheet's top card, the rule form's first
/// card after its details):
///
/// - Create as (while repeating): Draft / Transaction, with a footnote on where the rule lives (this
///   iPhone, or everyone in the space) and what each occurrence becomes.
/// - Schedule: optional leading rows (the rule form's Starts), Repeat (menu, its value in the accent
///   color; the other menus' values are secondary), Every (stepper), End repeat (Never / On date,
///   with a date row), and the summary footnote ("Every month on the 16th. Next: 16 Dec.").
/// - Keep from this transaction (while repeating, the Repeat sheet only): a section header, then the
///   Account and Amount switches (Draft only; Amount disabled while Account is off) and Tags, with a
///   footnote on what a switched-off field does.
/// - Reminder (while repeating): Remind me on the due day, Reminder time, and in red, when
///   notifications are off, a footnote saying so.
///
/// Lay it out in a vertical stack on a sheet background; it reads the notification permission when it
/// appears and again whenever the app becomes active (back from Settings, the red footnote clears). Turning Remind me on while notifications are off shows the "Notifications are off" alert,
/// whose Open Settings opens the app's notification settings.
public struct RepeatSettingsSection<ScheduleHeader: View>: View {
    // MARK: - Constructors

    /// - Parameter scheduleHeader: rows above Repeat in the schedule card (the rule form's Starts row).
    ///   Each row draws its own bottom separator.
    public init(
        viewModel: RepeatSettingsViewModel,
        @ViewBuilder scheduleHeader: () -> ScheduleHeader
    ) {
        self.viewModel = viewModel
        self.scheduleHeader = scheduleHeader()
    }

    // MARK: - UI Structure

    public var body: some View {
        VStack(spacing: Spacing.lg) {
            if viewModel.isRepeating {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    createAsCard
                    footnote(viewModel.createAsFootnote, isWarning: false)
                        .accessibilityIdentifier(UITestIdentifiers.Repeat.createAsFootnote)
                }
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                scheduleCard
                if let summary = viewModel.summary {
                    footnote(summary, isWarning: false)
                        .accessibilityIdentifier(UITestIdentifiers.Repeat.summary)
                }
            }
            if viewModel.isRepeating {
                if viewModel.showsKeepSection {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        SectionHeader(Strings.Recurring.keepSectionHeader)
                        keepCard
                        footnote(viewModel.keepFootnote, isWarning: false)
                            .accessibilityIdentifier(UITestIdentifiers.Repeat.keepFootnote)
                    }
                }
                if viewModel.showsReminder {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        optionsCard
                        if let optionsFootnote = viewModel.optionsFootnote {
                            footnote(optionsFootnote, isWarning: viewModel.isOptionsFootnoteWarning)
                                .accessibilityIdentifier(UITestIdentifiers.Repeat.optionsFootnote)
                        }
                    }
                }
            }
        }
        .task(id: scenePhase) {
            // On appear, and again on return from Settings, where notifications may have been turned on.
            guard scenePhase == .active else { return }
            await viewModel.loadPermission()
        }
        .onChange(of: viewModel.isOptionsFootnoteWarning) { _, isWarning in
            if isWarning, let warning = viewModel.optionsFootnote {
                AccessibilityAnnouncement.post(warning)
            }
        }
        .alert(Strings.Recurring.notificationsOffTitle, isPresented: $viewModel.isNotificationsOffAlertPresented) {
            Button(Strings.Common.cancel, role: .cancel) {}
            Button(Strings.Recurring.notificationsOffOpenSettings) {
                analytics.track(.alertActionTapped(alertId: Constants.notificationsOffAlertId, action: .confirm))
                openNotificationSettings()
            }
        } message: {
            Text(Strings.Recurring.notificationsOffMessage)
        }
    }

    private var scheduleCard: some View {
        VStack(spacing: 0) {
            scheduleHeader
            menuRow(
                title: Strings.Common.repeatTitle,
                options: viewModel.frequencyOptions,
                optionTitle: frequencyTitle,
                selection: Binding(get: { viewModel.frequency }, set: { viewModel.setFrequency($0) }),
                showsSeparator: viewModel.isRepeating,
                isValueAccented: true
            )
            .accessibilityIdentifier(UITestIdentifiers.Repeat.frequencyMenu)
            if viewModel.isRepeating {
                intervalRow
                menuRow(
                    title: Strings.Recurring.endRepeat,
                    options: [false, true],
                    optionTitle: { $0 ? Strings.Recurring.onDate : Strings.Recurring.never },
                    selection: Binding(get: { viewModel.endDate != nil }, set: { viewModel.setEndsOnDate($0) }),
                    showsSeparator: viewModel.endDate != nil
                )
                .accessibilityIdentifier(UITestIdentifiers.Repeat.endRepeatMenu)
                if let endDate = viewModel.endDate {
                    endDateRow(endDate)
                }
            }
        }
        .cardBackground(.raised)
    }

    private var intervalRow: some View {
        Stepper(
            value: Binding(get: { viewModel.interval }, set: { viewModel.setInterval($0) }),
            in: viewModel.intervalRange
        ) {
            HStack(spacing: Spacing.sm) {
                Text(Strings.Recurring.every)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                Spacer(minLength: Spacing.xs)
                Text(viewModel.intervalText ?? "")
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.secondary)
                    .lineLimit(1)
            }
        }
        .accessibilityLabel(Strings.Recurring.every)
        .accessibilityValue(viewModel.intervalText ?? "")
        .accessibilityIdentifier(UITestIdentifiers.Repeat.intervalStepper)
        .rowLayout(showsSeparator: true)
    }

    private var createAsCard: some View {
        menuRow(
            title: Strings.Recurring.createAs,
            options: RepeatSettingsViewModel.CreateAs.allCases,
            optionTitle: createAsTitle,
            selection: Binding(get: { viewModel.createAs }, set: { viewModel.setCreateAs($0) }),
            showsSeparator: false
        )
        .accessibilityIdentifier(UITestIdentifiers.Repeat.createAsMenu)
        .cardBackground(.raised)
    }

    private var keepCard: some View {
        VStack(spacing: 0) {
            if viewModel.showsKeepAccountAndAmount {
                toggleRow(
                    Strings.Common.account,
                    isOn: Binding(get: { viewModel.keepsAccount }, set: { viewModel.setKeepsAccount($0) })
                )
                .accessibilityIdentifier(UITestIdentifiers.Repeat.keepAccountToggle)
                toggleRow(
                    Strings.Recurring.formAmount,
                    isOn: Binding(get: { viewModel.keepsAmount }, set: { viewModel.setKeepsAmount($0) })
                )
                .disabled(!viewModel.isKeepAmountEnabled)
                .accessibilityIdentifier(UITestIdentifiers.Repeat.keepAmountToggle)
            }
            toggleRow(
                Strings.Common.formTags,
                isOn: Binding(get: { viewModel.keepsTags }, set: { viewModel.setKeepsTags($0) }),
                showsSeparator: false
            )
            .accessibilityIdentifier(UITestIdentifiers.Repeat.keepTagsToggle)
        }
        .cardBackground(.raised)
    }

    private var optionsCard: some View {
        VStack(spacing: 0) {
            toggleRow(
                Strings.Recurring.remindMe,
                isOn: Binding(
                    get: { viewModel.remindsOnDueDay },
                    set: { newValue in Task { await viewModel.setRemindsOnDueDay(newValue) } }
                ),
                showsSeparator: viewModel.remindsOnDueDay
            )
            .accessibilityIdentifier(UITestIdentifiers.Repeat.remindToggle)
            if viewModel.remindsOnDueDay {
                DatePicker(
                    Strings.Recurring.reminderTime,
                    selection: Binding(get: { viewModel.reminderTime }, set: { viewModel.setReminderTime($0) }),
                    displayedComponents: [.hourAndMinute]
                )
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
                .tint(AppColors.accent)
                .accessibilityIdentifier(UITestIdentifiers.Repeat.reminderTimePicker)
                .rowLayout(showsSeparator: false)
            }
        }
        .cardBackground(.raised)
    }

    // MARK: - Private Variables

    @Bindable private var viewModel: RepeatSettingsViewModel
    @Environment(\.scenePhase)
    private var scenePhase
    @Environment(\.openURL)
    private var openURL
    @Environment(\.analyticsService)
    private var analytics
    private let scheduleHeader: ScheduleHeader

    // MARK: - Constants

    private enum Constants {
        // Computed: a generic type can't have static stored properties.
        static var notificationsOffAlertId: String { "recurring_notifications_off" }
    }
}

public extension RepeatSettingsSection where ScheduleHeader == EmptyView {
    /// The Repeat sheet: no rows above Repeat.
    init(viewModel: RepeatSettingsViewModel) {
        self.init(viewModel: viewModel) { EmptyView() }
    }
}

// MARK: - Private Methods

private extension RepeatSettingsSection {
    func openNotificationSettings() {
        guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else {
            Logger.shared.error("[RepeatSettings] The notification settings URL isn't valid")
            return
        }
        openURL(url)
    }

    func endDateRow(_ endDate: Date) -> some View {
        DatePicker(
            Strings.Recurring.endDate,
            selection: Binding(get: { endDate }, set: { viewModel.setEndDate($0) }),
            // Closed, because SkipUI has no picker for an open range.
            in: viewModel.earliestEndDate...Date.distantFuture,
            displayedComponents: [.date]
        )
        .font(AppFonts.body)
        .foregroundStyle(AppColors.Text.primary)
        .tint(AppColors.accent)
        .accessibilityIdentifier(UITestIdentifiers.Repeat.endDatePicker)
        .rowLayout(showsSeparator: false)
    }

    /// A row that opens a menu of `options`.
    ///
    /// The title, then the current value with ⌃⌄ in the secondary text color, or in the accent color when
    /// `isValueAccented` (Repeat; secondary while disabled). VoiceOver reads the title as the name and the
    /// value.
    func menuRow<Value: Hashable>(
        title: String,
        options: [Value],
        optionTitle: @escaping (Value) -> String,
        selection: Binding<Value>,
        showsSeparator: Bool,
        isValueAccented: Bool = false
    ) -> some View {
        let value = optionTitle(selection.wrappedValue)
        return Menu {
            Picker(title, selection: selection) {
                ForEach(options, id: \.self) { option in
                    Text(optionTitle(option)).tag(option)
                }
            }
        } label: {
            MenuRowLabel(title: title, value: value, isValueAccented: isValueAccented)
                .rowLayout(showsSeparator: showsSeparator)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }

    func toggleRow(
        _ title: String,
        isOn: Binding<Bool>,
        showsSeparator: Bool = true
    ) -> some View {
        Toggle(isOn: isOn) {
            ToggleRowTitle(title: title)
        }
        .tint(AppColors.accent)
        .rowLayout(showsSeparator: showsSeparator)
    }

    func footnote(
        _ text: String,
        isWarning: Bool
    ) -> some View {
        Text(text)
            .font(AppFonts.footnote)
            .foregroundStyle(isWarning ? AppColors.Money.negative : AppColors.Text.secondary)
            .padding(.horizontal, Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    func frequencyTitle(_ frequency: RepeatSettingsViewModel.Frequency) -> String {
        switch frequency {
        case .never: Strings.Recurring.never
        case .repeats(let frequency): RepeatFormatting.frequencyName(frequency) ?? frequency.storedValue
        }
    }

    func createAsTitle(_ createAs: RepeatSettingsViewModel.CreateAs) -> String {
        switch createAs {
        case .draft: Strings.Recurring.createAsDraft
        case .transaction: Strings.Recurring.createAsTransaction
        }
    }
}

// MARK: - ToggleRowTitle

/// A switch row's title: primary text, tertiary while the switch is disabled (Keep: Amount while
/// Account is off).
struct ToggleRowTitle: View {
    // MARK: - Public Variables

    let title: String

    // MARK: - UI Structure

    var body: some View {
        Text(title)
            .font(AppFonts.body)
            .foregroundStyle(isEnabled ? AppColors.Text.primary : AppColors.Text.tertiary)
    }

    // MARK: - Private Variables

    @Environment(\.isEnabled)
    private var isEnabled
}

// MARK: - MenuRowLabel

/// Title on the left, the menu's value and ⌃⌄ on the right: secondary text, or the accent color for
/// an accented value while enabled. The color is set explicitly, since a `Menu` label otherwise takes
/// the accent tint.
struct MenuRowLabel: View {
    // MARK: - Public Variables

    let title: String
    let value: String
    let isValueAccented: Bool

    // MARK: - UI Structure

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Text(title)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
            Spacer(minLength: Spacing.xs)
            HStack(spacing: Spacing.xxs) {
                Text(value)
                    .font(AppFonts.body)
                    .lineLimit(1)
                Image(icon: Icons.Recurring.menuChevron)
                    .font(AppFonts.caption)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(isValueAccented && isEnabled ? AppColors.accent : AppColors.Text.secondary)
        }
        .contentShape(Rectangle())
    }

    // MARK: - Private Variables

    @Environment(\.isEnabled)
    private var isEnabled
}

// MARK: - Row layout

private extension View {
    /// A 44 pt card row with the card's horizontal padding and an inset bottom separator.
    func rowLayout(showsSeparator: Bool) -> some View {
        padding(.horizontal, Spacing.md)
            .frame(minHeight: Size.touchTarget)
            .overlay(alignment: .bottom) {
                if showsSeparator {
                    AppColors.separator
                        .frame(height: RepeatRowMetrics.separatorHeight)
                        .padding(.leading, Spacing.md)
                }
            }
    }
}

/// Layout constants of the rows (a generic view can't hold static stored properties).
private enum RepeatRowMetrics {
    static let separatorHeight: CGFloat = 1
}
