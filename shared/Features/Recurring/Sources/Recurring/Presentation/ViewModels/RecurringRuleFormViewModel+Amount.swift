import Assets
import CoreDomain
import CoreUI
import Foundation

// MARK: - Account and amount rows

/// What the Account and Amount rows show. A draft rule may have Any account and Any amount, but an
/// amount needs an account (its currency); a Transaction rule needs both (`RecurringRule.validate()`).
public extension RecurringRuleFormViewModel {
    // MARK: - Public Variables

    /// The Amount row opens the amount sheet only with an account: an amount needs its currency.
    var isAmountEnabled: Bool {
        accountId != nil
    }

    /// Under the first card while there is no account: why Amount is disabled.
    var accountFootnote: String? {
        accountId == nil ? Strings.Recurring.formAmountNeedsAccount : nil
    }

    /// The Account row's value: the account, "Any account" for a draft rule without one, else nothing.
    var accountName: String? {
        if let account { return account.name }
        return accountId == nil && allowsAnyAccount ? Strings.Recurring.formAnyAccount : nil
    }

    /// The Account row shows ⓧ instead of the chevron: a draft rule with an account can clear it.
    var showsClearAccountButton: Bool {
        allowsAnyAccount && accountId != nil
    }

    /// The Account row's catalogue icon: the account's own, else its type's; nil until one is chosen.
    var accountIconId: String? { account.map { $0.icon ?? $0.type.iconId } }

    /// Any amount is for draft rules only: an automatic transaction needs its amount.
    var allowsAnyAmount: Bool {
        repeatSettings.createAs == .draft
    }

    /// Any account is for draft rules only: an automatic transaction needs its account.
    var allowsAnyAccount: Bool {
        repeatSettings.createAs == .draft
    }
}

// MARK: - Amount sheet

/// What the rule form's amount sheet (`AmountKeypadSheet`) shows.
public struct RecurringAmountSheetState: Identifiable, Equatable {
    // MARK: - Public Variables

    /// The amount as typed ("12.5"); empty is Any amount.
    public let amountValue: String
    public let currency: String
    public let isConfirmEnabled: Bool

    /// One sheet at a time: typing updates it in place.
    public var id: String { "amount" }
}

/// The rule form's amount sheet (amount, keypad, Done): empty is Any amount, for draft rules only.
extension RecurringRuleFormViewModel {
    // MARK: - Public Variables

    /// The amount sheet while it is open.
    public var amountSheetState: RecurringAmountSheetState? {
        guard let amountInput else { return nil }
        return RecurringAmountSheetState(
            amountValue: amountInput,
            currency: account?.currencyCode ?? "",
            isConfirmEnabled: canConfirmAmount(amountInput)
        )
    }

    // MARK: - Internal

    /// Done is enabled: a positive amount, or nothing for a draft rule (Any amount).
    func canConfirmAmount(_ input: String) -> Bool {
        if input.isEmpty { return allowsAnyAmount }
        return parsedAmount(input).map { $0 > .zero } ?? false
    }

    func parsedAmount(_ input: String) -> Amount? {
        // Rounded to the account's currency, as the transaction form does.
        Amount(string: input, fractionDigits: Amount.fractionDigits(currencyCode: account?.currencyCode ?? ""))
    }
}
