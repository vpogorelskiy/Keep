import Assets
import CoreDomain
import CoreUI
import Foundation
import RecurringApi

/// How a row in the Drafts section says where the draft comes from.
///
/// The category icon stays the catalogue icon; only the subtitle changes (Penpot "Transactions /
/// Light — Drafts"):
///
/// - Recurring: ↻ + "Weekly · Food & Drink" (just the category when the rule is gone), "Any amount"
///   for a rule without a fixed amount, and a trailing swipe that reads Skip.
/// - Siri: a mic + the spoken text, or "Interpreting…" while it waits for interpretation (the title is
///   then the spoken text in quotes and the amount column stays empty); a grey mic in the icon circle
///   while it has no category.
/// - Apple Pay (a draft with a Wallet card or merchant): the stacked-layers glyph, like the Shortcuts
///   automation that sends the payment, in the subtitle and, without a category, in the icon circle.
enum DraftRowOrigin {
    // MARK: - Public Methods

    /// - Parameter rule: The recurring draft's rule, or `nil` when it is gone or couldn't be read.
    static func apply(
        to row: inout TransactionRowViewModel,
        draft: TransactionDraft,
        rule: RecurringRule?
    ) {
        if draft.recurrence != nil {
            applyRecurring(to: &row, draft: draft, rule: rule)
        } else if draft.walletCard != nil || draft.walletMerchant != nil {
            applyApplePay(to: &row)
        } else {
            applySiri(to: &row, draft: draft)
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let separator = " \u{00B7} "
    }
}

// MARK: - Private Methods

private extension DraftRowOrigin {
    static func applyRecurring(
        to row: inout TransactionRowViewModel,
        draft: TransactionDraft,
        rule: RecurringRule?
    ) {
        row.isRecurringDraft = true
        row.subtitleGlyph = MoneyRow.Glyph(
            systemName: Icons.Transactions.repeat,
            accessibilityLabel: Strings.Transactions.draftRepeats
        )
        let frequency = rule.flatMap { RepeatFormatting.frequencyText($0.frequency, interval: $0.interval) }
        let category = row.categoryName.flatMap { $0.isEmpty ? nil : $0 }
        let parts = [frequency, category].compactMap { $0 }
        row.listSubtitle = parts.isEmpty
            ? Strings.Common.typeName(draft.transaction.type.rawValue)
            : parts.joined(separator: Constants.separator)
        // A rule's fixed amount is never zero, so a zero amount is Any amount.
        let amount = draft.transaction.type == .income ? draft.transaction.toAmount : draft.transaction.fromAmount
        row.isAnyAmount = amount == .zero
    }

    static func applyApplePay(to row: inout TransactionRowViewModel) {
        row.subtitleGlyph = MoneyRow.Glyph(
            systemName: Icons.Transactions.applePayDraft,
            accessibilityLabel: Strings.Transactions.draftFromApplePay
        )
        if row.categoryName == nil, !row.isGroupTransaction {
            row.categoryIcon = Icons.Transactions.applePayDraft
        }
    }

    static func applySiri(
        to row: inout TransactionRowViewModel,
        draft: TransactionDraft
    ) {
        row.subtitleGlyph = MoneyRow.Glyph(
            systemName: Icons.Transactions.siriDraft,
            accessibilityLabel: Strings.Transactions.draftFromSiri
        )
        let spokenText = draft.spokenText.trimmingCharacters(in: .whitespacesAndNewlines)
        if draft.needsInterpretation {
            row.listSubtitle = Strings.Transactions.draftInterpreting
            // Nothing is known yet: no amount, no account (a bare Siri draft has neither).
            row.hidesAmount = true
            if !spokenText.isEmpty {
                row.spokenTitle = Strings.Transactions.draftSpokenText(spokenText)
            }
        } else if !spokenText.isEmpty {
            row.listSubtitle = spokenText
        }
        if row.categoryName == nil, !row.isGroupTransaction {
            row.categoryIcon = Icons.Transactions.siriDraft
        }
    }
}
