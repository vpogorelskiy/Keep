import Assets
import CoreUI
import Icons
import SwiftUI

/// Full-width category button with an optional clear button (CoreUI `SelectionButton`).
struct CategoryButton: View {
    // MARK: - Constructors

    init(
        row: SelectionRowViewModel.State,
        onTap: @escaping () -> Void,
        onClear: (() -> Void)? = nil
    ) {
        self.row = row
        self.onTap = onTap
        self.onClear = onClear
    }

    // MARK: - UI Structure

    var body: some View {
        SelectionButton(
            row: row,
            accessibilityIdentifier: UITestIdentifiers.Transactions.categoryRow,
            clear: onClear.map { SelectionButton.Clear(label: Strings.Common.clear, action: $0) },
            onTap: onTap
        )
    }

    // MARK: - Private Variables

    private let row: SelectionRowViewModel.State
    private let onTap: () -> Void
    /// Shown as a clear (✕) button while a category is set; nil hides it (split sheets).
    private let onClear: (() -> Void)?
}

/// Tags: a leading tag chip that opens the tag picker, then selected tags (selected chips) and
/// suggested tags ("+ tag"). CoreUI `TagChipsRow` with the transaction form's identifiers.
struct TransactionTagsRow: View {
    // MARK: - Constructors

    init(
        tags: [TagChipState],
        outlinesSelected: Bool = false,
        onOpenPicker: @escaping () -> Void,
        onToggle: @escaping (String) -> Void
    ) {
        self.tags = tags
        self.outlinesSelected = outlinesSelected
        self.onOpenPicker = onOpenPicker
        self.onToggle = onToggle
    }

    // MARK: - UI Structure

    var body: some View {
        TagChipsRow(
            tags: tags,
            outlinesSelected: outlinesSelected,
            pickerLabel: Strings.Common.formTags,
            pickerAccessibilityIdentifier: UITestIdentifiers.Transactions.tagsAddButton,
            rowAccessibilityIdentifier: UITestIdentifiers.Transactions.tagsRow,
            onOpenPicker: onOpenPicker,
            onToggle: onToggle
        )
    }

    // MARK: - Private Variables

    private let tags: [TagChipState]
    private let outlinesSelected: Bool
    private let onOpenPicker: () -> Void
    private let onToggle: (String) -> Void
}

/// One-line note preview; tapping opens the note editor.
struct TransactionNoteRow: View {
    // MARK: - Constructors

    init(
        notes: String,
        onTap: @escaping () -> Void
    ) {
        self.notes = notes
        self.onTap = onTap
    }

    // MARK: - UI Structure

    var body: some View {
        Button(action: onTap) {
            HStack {
                Text(notes.isEmpty ? Strings.Transactions.formNotesPlaceholder : notes)
                    .font(AppFonts.body)
                    .foregroundStyle(notes.isEmpty ? AppColors.Text.tertiary : AppColors.Text.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: Size.touchTarget)
            .background(
                AppColors.Background.surfaceRaised,
                in: RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.Transactions.noteRow)
    }

    // MARK: - Private Variables

    private let notes: String
    private let onTap: () -> Void
}
