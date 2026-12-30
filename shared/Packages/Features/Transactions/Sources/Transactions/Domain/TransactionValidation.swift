import CoreDomain
import Foundation
import TransactionsApi

/// Shared validation for transaction forms and persisted `Transaction` values (draft vs non-draft).
public enum TransactionValidation {

    // MARK: - Form (string fields + selection)

    /// The form fields that decide whether it can be saved.
    public struct FormInput: Equatable, Sendable {
        public var isDraft: Bool
        public var type: TransactionType
        public var fromAmount: String
        public var toAmount: String
        public var fromAccountId: String?
        public var toAccountId: String?
        public var fromCurrencyCode: String
        public var toCurrencyCode: String

        public init(
            isDraft: Bool,
            type: TransactionType,
            fromAmount: String,
            toAmount: String,
            fromAccountId: String?,
            toAccountId: String?,
            fromCurrencyCode: String,
            toCurrencyCode: String
        ) {
            self.isDraft = isDraft
            self.type = type
            self.fromAmount = fromAmount
            self.toAmount = toAmount
            self.fromAccountId = fromAccountId
            self.toAccountId = toAccountId
            self.fromCurrencyCode = fromCurrencyCode
            self.toCurrencyCode = toCurrencyCode
        }
    }

    /// Whether the form can be saved.
    ///
    /// Drafts and other transactions follow different rules. Amounts are checked after rounding to
    /// their currency, so `"0.4"` JPY, which saves as 0, is rejected.
    public static func isFormValid(_ input: FormInput) -> Bool {
        if input.isDraft {
            if !input.fromAmount.isEmpty, parsedAmount(input.fromAmount) == nil {
                return false
            }
        } else {
            guard let amountValue = parsedAmount(input.fromAmount, currencyCode: input.fromCurrencyCode),
                  amountValue != 0 else {
                return false
            }
        }

        guard input.fromAccountId != nil else {
            return false
        }

        if input.type == .transfer, !input.isDraft {
            guard let toId = input.toAccountId,
                  let fromId = input.fromAccountId,
                  toId != fromId else {
                return false
            }
            if input.fromCurrencyCode != input.toCurrencyCode {
                guard let toValue = parsedAmount(input.toAmount, currencyCode: input.toCurrencyCode),
                      toValue != 0 else {
                    return false
                }
            }
        }

        return true
    }

    /// Returns the form amount `input` rounded to the precision of `currencyCode`.
    ///
    /// `input` is as ``validatedAmountInput(_:)`` produces it. An empty `currencyCode` applies no
    /// rounding. The result is `nil` when `input` isn't a number or exceeds `Amount.maxInputMagnitude`.
    public static func parsedAmount(_ input: String, currencyCode: String = "") -> Amount? {
        return Amount(string: input, fractionDigits: Amount.fractionDigits(currencyCode: currencyCode))
    }

    /// Keeps the digits of `input` and its first decimal separator, comma or dot, which becomes a dot.
    public static func validatedAmountInput(_ input: String) -> String {
        var result = ""
        var seenSeparator = false

        for (index, c) in input.enumerated() {
            if c.isNumber {
                result.append(c)
            } else if (c == "," || c == ".") && !seenSeparator {
                result.append(".")
                seenSeparator = true
            }
        }
        return result
    }

    // MARK: - Persisted transaction (e.g. confirming a draft from the list)

    /// Validates a non-draft transaction before it is created or updated; a draft always passes.
    public static func validateNonDraft(_ transaction: Transaction) throws {
        if transaction.isDraft { return }
        switch transaction.type {
        case .expense:
            guard transaction.fromAmount != 0 else { throw TransactionError.invalidAmount }
            guard !transaction.fromAccountId.isEmpty else { throw TransactionError.invalidAccount }
        case .income:
            guard transaction.toAmount != 0 else { throw TransactionError.invalidAmount }
            guard !transaction.toAccountId.isEmpty else { throw TransactionError.invalidAccount }
        case .transfer:
            guard transaction.fromAmount != 0 else { throw TransactionError.invalidAmount }
            guard !transaction.fromAccountId.isEmpty else { throw TransactionError.invalidAccount }
            guard !transaction.toAccountId.isEmpty else { throw TransactionError.invalidDestinationAccount }
            guard transaction.toAccountId != transaction.fromAccountId else { throw TransactionError.invalidDestinationAccount }
        }
    }

    /// Whether the transaction satisfies the rules for a finalized, non-draft record.
    ///
    /// - Parameter accountCurrencyCode: Returns the currency code of an account id, or `nil` when unknown.
    public static func isValidAsNonDraft(
        _ transaction: Transaction,
        accountCurrencyCode: (String) -> String?
    ) -> Bool {
        switch transaction.type {
        case .expense:
            guard transaction.fromAmount != 0 else { return false }
            guard !transaction.fromAccountId.isEmpty else { return false }
            return true

        case .income:
            guard transaction.toAmount != 0 else { return false }
            guard !transaction.toAccountId.isEmpty else { return false }
            return true

        case .transfer:
            guard transaction.fromAmount != 0 else { return false }
            guard !transaction.fromAccountId.isEmpty else { return false }
            guard !transaction.toAccountId.isEmpty, transaction.toAccountId != transaction.fromAccountId else {
                return false
            }
            let fromCurrency = accountCurrencyCode(transaction.fromAccountId)
            let toCurrency = accountCurrencyCode(transaction.toAccountId)
            if let fromCurrency, let toCurrency, fromCurrency != toCurrency {
                guard transaction.toAmount != 0 else { return false }
            }
            return true
        }

    }
}
