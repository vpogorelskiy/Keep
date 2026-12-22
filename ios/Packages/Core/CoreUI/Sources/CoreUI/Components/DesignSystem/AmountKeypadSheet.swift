#if !os(Android)
import Assets
import SwiftUI

/// The short keypad sheet over a form.
///
/// A title with ✕, the amount as on Add Transaction (with an optional hint under it), an optional accessory
/// (Split's category button), the keypad and the confirm button. Its height follows its content. Used by
/// Split Transaction (Receipt Total, Add Category) and the Recurring form's Amount.
public struct AmountKeypadSheet<Accessory: View>: View {
    // MARK: - Constructors

    public init(
        title: String,
        amountValue: String,
        currency: String,
        hint: String? = nil,
        isHintNegative: Bool = false,
        confirmTitle: String,
        isConfirmEnabled: Bool,
        onKey: @escaping (KeypadKey) -> Void,
        onConfirm: @escaping () -> Void,
        onClose: @escaping () -> Void,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.title = title
        self.amountValue = amountValue
        self.currency = currency
        self.hint = hint
        self.isHintNegative = isHintNegative
        self.confirmTitle = confirmTitle
        self.isConfirmEnabled = isConfirmEnabled
        self.onKey = onKey
        self.onConfirm = onConfirm
        self.onClose = onClose
        self.accessory = accessory()
    }

    // MARK: - UI Structure

    public var body: some View {
        VStack(spacing: Spacing.sm) {
            header
            VStack(spacing: Spacing.xxs) {
                AmountValueView(value: amountValue, currency: currency)
                if let hint {
                    Text(hint)
                        .font(AppFonts.footnote)
                        .foregroundStyle(isHintNegative ? AppColors.Money.negative : AppColors.Text.secondary)
                        .accessibilityIdentifier(UITestIdentifiers.AmountSheet.hint)
                }
            }
            .padding(.vertical, Spacing.md)
            .frame(maxWidth: .infinity)
            .cardBackground(.raised)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(UITestIdentifiers.AmountSheet.amount)

            accessory

            KeypadView(decimalSeparator: AmountInputBuffer.decimalSeparator, deleteLabel: Strings.Common.delete, onKey: onKey)

            PrimaryActionButton(confirmTitle, isEnabled: isConfirmEnabled, action: onConfirm)
                .accessibilityIdentifier(UITestIdentifiers.AmountSheet.confirmButton)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.md)
        .padding(.bottom, Spacing.sm)
        .background(AppColors.Background.sheet)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        .presentationDetents([.height(max(contentHeight, Constants.minimumHeight))])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(CornerRadius.sheet)
    }

    private var header: some View {
        ZStack {
            Text(title)
                .font(AppFonts.headline)
                .foregroundStyle(AppColors.Text.primary)
                .accessibilityAddTraits(.isHeader)
            HStack {
                GlassIconButton(
                    systemName: Icons.DesignSystem.close,
                    accessibilityLabel: Strings.Common.close,
                    action: onClose
                )
                .accessibilityIdentifier(UITestIdentifiers.AmountSheet.closeButton)
                Spacer()
            }
        }
    }

    // MARK: - Private Variables

    @State private var contentHeight: CGFloat = Constants.minimumHeight

    private let title: String
    private let amountValue: String
    private let currency: String
    private let hint: String?
    private let isHintNegative: Bool
    private let confirmTitle: String
    private let isConfirmEnabled: Bool
    private let onKey: (KeypadKey) -> Void
    private let onConfirm: () -> Void
    private let onClose: () -> Void
    private let accessory: Accessory

    // MARK: - Constants

    private enum Constants {
        // Computed: a generic type has no static stored properties.
        static var minimumHeight: CGFloat { 320 }
    }
}

public extension AmountKeypadSheet where Accessory == EmptyView {
    /// The sheet without an accessory: an amount alone.
    init(
        title: String,
        amountValue: String,
        currency: String,
        hint: String? = nil,
        isHintNegative: Bool = false,
        confirmTitle: String,
        isConfirmEnabled: Bool,
        onKey: @escaping (KeypadKey) -> Void,
        onConfirm: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.init(
            title: title,
            amountValue: amountValue,
            currency: currency,
            hint: hint,
            isHintNegative: isHintNegative,
            confirmTitle: confirmTitle,
            isConfirmEnabled: isConfirmEnabled,
            onKey: onKey,
            onConfirm: onConfirm,
            onClose: onClose
        ) {
            EmptyView()
        }
    }
}
#endif
