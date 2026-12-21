#if canImport(UIKit)
#if DEBUG
import Assets
import SwiftUI

/// Developer-only catalogue of every Calm Native token, text style and component, in Light and
/// Dark. Reached from the developer section in Settings and by the `--design-system-gallery`
/// launch argument. Compiled into Debug builds only, so labels are intentionally not localized.
public struct DesignSystemGalleryView: View {
    private let onClose: (() -> Void)?

    @State private var isDark = false
    @State private var segment = 0
    @State private var query = ""
    @State private var toast: Toast?
    @State private var isRecognized = false
    @State private var showsConfirmation = false
    @State private var showsPicker = false

    public init(onClose: (() -> Void)? = nil) {
        self.onClose = onClose
    }

    public var body: some View {
        List {
            colorsSection
            typographySection
            buttonsSection
            controlsSection
            rowsSection
            cardsSection
            keypadSection
            sheetsSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Design System")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Toggle("Dark", isOn: $isDark)
                    .toggleStyle(.switch)
                    .accessibilityIdentifier(UITestIdentifiers.DesignSystemGallery.darkToggle)
            }
            if let onClose {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close", action: onClose)
                }
            }
        }
        .toast($toast)
        .sheet(isPresented: $showsConfirmation) { confirmationSample }
        .sheet(isPresented: $showsPicker) { pickerSample }
        .preferredColorScheme(isDark ? .dark : .light)
        .accessibilityIdentifier(UITestIdentifiers.DesignSystemGallery.root)
    }

    // MARK: - Tokens

    private var colorsSection: some View {
        Section("Colors (contrast on bg-surface / bg-sheet)") {
            ForEach(ColorToken.allCases, id: \.self) { token in
                HStack(spacing: Spacing.sm) {
                    RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
                        .fill(token.color)
                        .frame(width: Size.touchTarget, height: Size.touchTarget)
                        .overlay(
                            RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
                                .strokeBorder(AppColors.separator)
                        )
                    Text(token.rawValue)
                        .font(AppFonts.body)
                    Spacer()
                    Text(contrastText(for: token))
                        .font(AppFonts.footnote)
                        .monospacedDigit()
                        .foregroundStyle(AppColors.Text.secondary)
                }
            }
        }
    }

    private func contrastText(for token: ColorToken) -> String {
        let style: UIUserInterfaceStyle = isDark ? .dark : .light
        let surface = ColorContrast.ratio(of: token, on: .bgSurface, style: style)
        let sheet = ColorContrast.ratio(of: token, on: .bgSheet, style: style)
        return String(format: "%.1f / %.1f", surface, sheet)
    }

    private var typographySection: some View {
        Section("Typography") {
            Text("title1-emphasized").font(AppFonts.title1Emphasized)
            Text("headline").font(AppFonts.headline)
            Text("body").font(AppFonts.body)
            Text("body-emphasized").font(AppFonts.bodyEmphasized)
            Text("subheadline").font(AppFonts.subheadline)
            Text("control").font(AppFonts.control)
            Text("footnote-emphasized").font(AppFonts.footnoteEmphasized)
            Text("caption-emphasized").font(AppFonts.captionEmphasized)
            AmountText("1,840.25", kind: .balance(isNegative: false), style: .hero)
            AmountText("1,840.25", kind: .balance(isNegative: false), style: .title)
            AmountText("1,126.00", kind: .balance(isNegative: false), style: .title2)
            AmountText("4.50", kind: .expense)
        }
    }

    // MARK: - Components

    private var buttonsSection: some View {
        Section("Buttons") {
            PrimaryActionButton("Save Expense") {}
            PrimaryActionButton("Delete Category", role: .destructive) {}
            PrimaryActionButton("Disabled", isEnabled: false) {}
            PrimaryActionButton("Loading", isLoading: true) {}
            HStack(spacing: Spacing.sm) {
                GlassIconButton(systemName: Icons.DesignSystem.Gallery.settings, accessibilityLabel: "Settings") {}
                CircleIconButton(image: Image(customSymbol: Icons.Transactions.split), accessibilityLabel: "Split across categories") {}
                GlassTextButton("Edit") {}
                ToolbarButtonGroup([
                    .init(systemName: Icons.DesignSystem.add, accessibilityLabel: "Add") {},
                    .init(systemName: Icons.DesignSystem.Gallery.reorder, accessibilityLabel: "Reorder") {},
                ])
                ConfirmButton(accessibilityLabel: "Done") {}
                ConfirmButton(accessibilityLabel: "Done", isEnabled: false) {}
            }
            .listRowBackground(AppColors.Background.grouped)
        }
    }

    private var controlsSection: some View {
        Section("Controls and chips") {
            CapsuleSegmentedControl(selection: $segment, segments: [.init(0, title: "Expense"), .init(1, title: "Income")])
            CapsuleSegmentedControl(
                selection: $segment,
                segments: [.init(0, title: "Expense"), .init(1, title: "Income"), .init(2, title: "Transfer")]
            )
            PeriodSwitcher(title: "October 2026", previousLabel: "Previous", nextLabel: "Next", canGoNext: false, onPrevious: {}, onNext: {})
                .listRowBackground(AppColors.Background.grouped)
            InlineSearchField(text: $query, placeholder: "Search", clearLabel: "Clear")
            BottomSearchBar(text: $query, placeholder: "Search", clearLabel: "Clear", closeLabel: "Close search", onClose: {})
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ChipButton("October 2026", isSelected: true) {}
                    ChipButton("Account", showsMenuIndicator: true) {}
                    ChipButton(systemImage: Icons.DesignSystem.Gallery.tag, kind: .tag, accessibilityLabel: "Tags") {}
                    ChipButton("groceries", kind: .tag, isSelected: true) {}
                }
            }
            .listRowBackground(AppColors.Background.grouped)
            Toggle("Recognized highlight", isOn: $isRecognized)
            Text("Food & Drinks")
                .font(AppFonts.body)
                .padding(.horizontal, Spacing.md)
                .frame(maxWidth: .infinity, minHeight: Size.touchTarget, alignment: .leading)
                .background(AppColors.Background.surface, in: Capsule())
                .recognizedHighlight(isRecognized, in: Capsule())
                .listRowBackground(AppColors.Background.grouped)
        }
    }

    private var rowsSection: some View {
        Section("Rows and icons") {
            HStack(spacing: Spacing.md) {
                CategoryIconView(iconId: "salad", size: .small)
                CategoryIconView(iconId: "coffee")
                CategoryIconView(iconId: "bus", size: .large)
                CategoryIconView(iconId: "bus", size: .large, on: .raised)
            }
            MoneyRow(iconId: "coffee", title: "Coffee", subtitle: "Food · Chase", amount: "$4.50", kind: .expense)
                .listRowInsets(EdgeInsets())
            MoneyRow(iconId: "banknotes", title: "Salary", subtitle: "Income · Chase", amount: "$2,500.00", kind: .income)
                .listRowInsets(EdgeInsets())
            MoneyRow(iconId: "exchange", title: "To Savings", subtitle: "Transfer", amount: "$100.00", kind: .transfer)
                .listRowInsets(EdgeInsets())
            MoneyRow(iconId: "card-teal", title: "Amex Gold", subtitle: "Credit · USD", amount: "$450.20", kind: .balance(isNegative: true))
                .listRowInsets(EdgeInsets())
            MoneyRow(iconId: "grocery-bag", title: "Groceries", subtitle: "Groceries · Cash", trailing: .placeholder("Any amount"), kind: .expense)
                .listRowInsets(EdgeInsets())
            AddRow("New Favorite") {}
                .listRowInsets(EdgeInsets())
            CategoryShareRow(iconId: "cutlery", title: "Food", amount: "$420.00", share: 0.38, percentText: "38%", color: AppColors.Chart.color(at: 0))
                .listRowInsets(EdgeInsets())
            FormRow("Categories", value: "14", systemImage: Icons.DesignSystem.Gallery.categories)
                .listRowInsets(EdgeInsets())
            FormRow("Shared access", systemImage: Icons.DesignSystem.Gallery.sharedAccess, accessory: .systemImage(Icons.DesignSystem.Gallery.locked))
                .listRowInsets(EdgeInsets())
            SectionHeader("Today", trailing: "−$22.00")
        }
    }

    private var cardsSection: some View {
        Section("Cards") {
            SummaryCard(
                caption: "October 2026",
                amount: "$1,840.25",
                kind: .balance(isNegative: false),
                details: [
                    .init(label: "Income", amount: "$2,500.00", kind: .income),
                    .init(label: "Expenses", amount: "$659.75", kind: .expense),
                ]
            )
            HStack(spacing: Spacing.sm) {
                FavoriteTile(iconId: "coffee", title: "Coffee", amount: "$4.50", kind: .expense, anyAmountText: "Any amount") {}
                FavoriteTile(iconId: "grocery-bag", title: "Groceries", amount: nil, kind: .expense, anyAmountText: "Any amount") {}
                FavoriteTile(addTitle: "New Favorite") {}
            }
            PlanOptionView(title: "Yearly", price: "$19.99 / year · $1.67 / month", badge: "Save 16%", isSelected: true) {}
            PlanOptionView(title: "Lifetime", price: "$29.99 once", isSelected: false) {}
            HStack(spacing: Spacing.xs) {
                ForEach(0...AppColors.Chart.count, id: \.self) { index in
                    Circle().fill(AppColors.Chart.color(at: index)).frame(width: Spacing.lg)
                }
            }
        }
        .listRowBackground(AppColors.Background.grouped)
    }

    private var keypadSection: some View {
        Section("Keypad and toast") {
            KeypadView(decimalSeparator: ".", deleteLabel: "Delete") { _ in }
            Button("Show Undo toast") {
                toast = Toast(message: "“Housing” deleted", systemImage: Icons.DesignSystem.Gallery.delete, actionTitle: "Undo")
            }
        }
        .listRowBackground(AppColors.Background.sheet)
    }

    private var sheetsSection: some View {
        Section("Sheet templates") {
            Button("Confirmation sheet") { showsConfirmation = true }
            Button("Picker sheet") { showsPicker = true }
        }
    }

    // MARK: - Sheet samples

    private var confirmationSample: some View {
        ConfirmationSheet(
            heroSystemImage: "trash",
            tone: .destructive,
            title: "Delete “Housing”?",
            message: "Its 4 subcategories will be deleted too. 23 transactions use these categories.",
            details: [
                .init(systemImage: Icons.DesignSystem.Gallery.move, title: "Move transactions to", value: "Other"),
                .init(systemImage: Icons.DesignSystem.Gallery.uncategorized, title: "Leave uncategorized"),
            ],
            closeLabel: "Close",
            primary: .init("Delete Category", role: .destructive) { showsConfirmation = false },
            onClose: { showsConfirmation = false }
        )
        .presentationDetents([.medium, .large])
        .preferredColorScheme(isDark ? .dark : .light)
    }

    private var pickerSample: some View {
        PickerSheet(
            title: "Choose Icon",
            closeLabel: "Close",
            confirmLabel: "Done",
            isConfirmEnabled: false,
            onClose: { showsPicker = false },
            onConfirm: { showsPicker = false }
        ) {
            MoneyRow(iconId: "salad", title: "Groceries", subtitle: "Food", amount: nil, kind: .expense, on: .raised)
                .cardBackground(.raised)
        } content: {
            KeypadView(decimalSeparator: ".", deleteLabel: "Delete") { _ in }
        }
        .presentationDetents([.large])
        .preferredColorScheme(isDark ? .dark : .light)
    }
}

#if !os(Android)
#Preview {
    NavigationStack {
        DesignSystemGalleryView()
    }
}
#endif
#endif
#endif
