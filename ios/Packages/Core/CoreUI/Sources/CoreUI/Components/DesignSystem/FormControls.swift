import Assets
import Icons
import SwiftUI

// Building blocks of the amount forms (Add Transaction, the split sheets, Add / Edit Favorite).

// MARK: - Amount input

/// Builds a keypad-edited amount string ("12.5"): digits append at the end, a single "." separator,
/// and delete removes the last character. Leading zeros before the separator are dropped.
public enum AmountInputBuffer {
    /// Returns `input` with `key` applied.
    public static func applying(_ key: KeypadKey, to input: String) -> String {
        var result = input
        switch key {
        case .digit(let digit):
            if !result.contains(Constants.separator) {
                result = String(result.drop { $0 == "0" })
            }
            result += String(digit)
        case .decimalSeparator:
            if !result.contains(Constants.separator) {
                result = result.isEmpty ? "0" + String(Constants.separator) : result + String(Constants.separator)
            }
        case .delete:
            if !result.isEmpty { result.removeLast() }
        }
        return result
    }

    /// The separator the keypad shows and `applying(_:to:)` writes.
    public static let decimalSeparator = String(Constants.separator)

    private enum Constants {
        static let separator: Character = "."
    }
}

// MARK: - Account pill

/// Account button shown inside an amount card: icon and account name on a rounded fill.
public struct AccountPill: View {
    // MARK: - Constructors

    public init(
        row: SelectionRowViewModel.State,
        fill: Color,
        accessibilityIdentifier: String,
        action: @escaping () -> Void
    ) {
        self.row = row
        self.fill = fill
        self.accessibilityIdentifier = accessibilityIdentifier
        self.action = action
    }

    // MARK: - UI Structure

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                if let icon = row.icon {
                    CatalogOrSystemIcon(iconId: icon)
                        .frame(width: Constants.iconSize, height: Constants.iconSize)
                }
                Text(row.title)
                    .font(AppFonts.body)
                    .foregroundStyle(row.isLoaded ? AppColors.Text.primary : AppColors.Text.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.sm)
            .frame(minHeight: Size.touchTarget)
            .background(fill, in: RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityIdentifier)
    }

    // MARK: - Private Variables

    private let row: SelectionRowViewModel.State
    private let fill: Color
    private let accessibilityIdentifier: String
    private let action: () -> Void

    // MARK: - Constants

    private enum Constants {
        static let iconSize: CGFloat = 28
    }
}

// MARK: - Amount value

/// Large amount with its currency code ("12.50 USD"). Inactive amounts (the unfocused transfer
/// card) are greyed but keep the same size so the layout doesn't move when focus changes.
/// `isCompact` (transfer: two cards above the keypad) uses the title size instead of the hero size.
public struct AmountValueView: View {
    // MARK: - Constructors

    public init(
        value: String,
        currency: String,
        isActive: Bool = true,
        isCompact: Bool = false
    ) {
        self.value = value
        self.currency = currency
        self.isActive = isActive
        self.isCompact = isCompact
    }

    // MARK: - UI Structure

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            amountText
                .foregroundStyle(isActive ? AppColors.Text.primary : AppColors.Text.tertiary)
                .lineLimit(1)
                .minimumScaleFactor(Constants.minimumScale)
                // Only long numbers shrink (width); a short card never shrinks the amount, so both
                // transfer amounts keep the same size.
                .fixedSize(horizontal: false, vertical: true)
            Text(currency.isEmpty ? Constants.noCurrency : currency)
                .font(AppFonts.subheadline)
                .foregroundStyle(AppColors.Text.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var amountText: some View {
        let text = Text(value.isEmpty ? Constants.zero : value)
        if isCompact {
            text.font(AppFonts.amountTitle)
        } else {
            text.amountHeroFont()
        }
    }

    // MARK: - Private Variables

    private let value: String
    private let currency: String
    private let isActive: Bool
    private let isCompact: Bool

    // MARK: - Constants

    private enum Constants {
        static let zero = "0"
        static let noCurrency = "—"
        static let minimumScale: CGFloat = 0.5
    }
}

// MARK: - Selection button

/// Full-width picker button (category) with an optional clear (✕) button while a value is set.
public struct SelectionButton: View {
    /// The ✕ shown while a value is set.
    public struct Clear {
        let label: String
        let action: () -> Void

        public init(
            label: String,
            action: @escaping () -> Void
        ) {
            self.label = label
            self.action = action
        }
    }

    // MARK: - Constructors

    /// - Parameter clear: shown as ✕ while `row` is loaded; `nil` hides it.
    public init(
        row: SelectionRowViewModel.State,
        accessibilityIdentifier: String,
        clear: Clear? = nil,
        onTap: @escaping () -> Void
    ) {
        self.row = row
        self.accessibilityIdentifier = accessibilityIdentifier
        self.clear = clear
        self.onTap = onTap
    }

    // MARK: - UI Structure

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            Button(action: onTap) {
                HStack(spacing: Spacing.sm) {
                    if let icon = row.icon {
                        CatalogOrSystemIcon(iconId: icon)
                            .frame(width: Constants.iconSize, height: Constants.iconSize)
                    }
                    Text(row.title)
                        .font(AppFonts.body)
                        .foregroundStyle(row.isLoaded ? AppColors.Text.primary : AppColors.Text.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(accessibilityIdentifier)

            if row.isLoaded, let clear {
                Button(action: clear.action) {
                    Image.clear()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(clear.label)
            }
        }
        .padding(.horizontal, Spacing.sm)
        .frame(minHeight: Size.touchTarget)
        .background(
            AppColors.Background.surfaceRaised,
            in: RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
        )
    }

    // MARK: - Private Variables

    private let row: SelectionRowViewModel.State
    private let accessibilityIdentifier: String
    private let clear: Clear?
    private let onTap: () -> Void

    // MARK: - Constants

    private enum Constants {
        static let iconSize: CGFloat = 28
    }
}

// MARK: - Tag chips

/// A tag in a `TagChipsRow`: selected tags show a check, suggested ones a "+".
public struct TagChipState: Equatable {
    // MARK: - Public Variables

    public let value: String
    public let isSelected: Bool

    // MARK: - Constructors

    public init(
        value: String,
        isSelected: Bool
    ) {
        self.value = value
        self.isSelected = isSelected
    }

    // MARK: - Public Methods

    /// The chips for a form's tag row.
    ///
    /// The selected tags (sorted), then up to five suggestions, most recently used first and filled up from
    /// all tags.
    public static func row(
        selected: [String],
        recent: [String],
        all: [String]
    ) -> [TagChipState] {
        var suggestions = recent.filter { !selected.contains($0) }
        for tag in all where !selected.contains(tag) && !suggestions.contains(tag) {
            if suggestions.count >= Constants.suggestionLimit { break }
            suggestions.append(tag)
        }
        return selected.sorted().map { TagChipState(value: $0, isSelected: true) }
            + suggestions.prefix(Constants.suggestionLimit).map { TagChipState(value: $0, isSelected: false) }
    }

    // MARK: - Constants

    private enum Constants {
        static let suggestionLimit = 5
    }
}

/// Tags: a leading tag chip that opens the tag picker, then selected and suggested tags.
public struct TagChipsRow: View {
    // MARK: - Constructors

    public init(
        tags: [TagChipState],
        outlinesSelected: Bool = false,
        pickerLabel: String,
        pickerAccessibilityIdentifier: String,
        rowAccessibilityIdentifier: String,
        onOpenPicker: @escaping () -> Void,
        onToggle: @escaping (String) -> Void
    ) {
        self.tags = tags
        self.outlinesSelected = outlinesSelected
        self.pickerLabel = pickerLabel
        self.pickerAccessibilityIdentifier = pickerAccessibilityIdentifier
        self.rowAccessibilityIdentifier = rowAccessibilityIdentifier
        self.onOpenPicker = onOpenPicker
        self.onToggle = onToggle
    }

    // MARK: - UI Structure

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.xs) {
                ChipButton(
                    systemImage: Icons.DesignSystem.tag,
                    kind: .tag,
                    on: .raised,
                    accessibilityLabel: pickerLabel,
                    action: onOpenPicker
                )
                .accessibilityIdentifier(pickerAccessibilityIdentifier)

                ForEach(tags, id: \.value) { tag in
                    ChipButton(
                        tag.value,
                        systemImage: tag.isSelected ? Icons.DesignSystem.tagSelected : Icons.DesignSystem.add,
                        kind: .tag,
                        isSelected: tag.isSelected,
                        on: .raised
                    ) {
                        onToggle(tag.value)
                    }
                    .overlay {
                        Capsule()
                            #if os(Android)
                            // `strokeBorder` is ambiguous in SkipUI.
                            .stroke(AppColors.accent, lineWidth: Constants.outlineWidth)
                            #else
                            .strokeBorder(AppColors.accent, lineWidth: Constants.outlineWidth)
                            #endif
                            .opacity(outlinesSelected && tag.isSelected ? 1 : 0)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .scrollClipDisabled()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(rowAccessibilityIdentifier)
    }

    // MARK: - Private Variables

    private let tags: [TagChipState]
    private let outlinesSelected: Bool
    private let pickerLabel: String
    private let pickerAccessibilityIdentifier: String
    private let rowAccessibilityIdentifier: String
    private let onOpenPicker: () -> Void
    private let onToggle: (String) -> Void

    // MARK: - Constants

    private enum Constants {
        static let outlineWidth: CGFloat = 1.5
    }
}
