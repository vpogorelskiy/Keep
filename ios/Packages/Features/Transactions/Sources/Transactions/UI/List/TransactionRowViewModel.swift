import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import Foundation
import SwiftUI

// MARK: - Transaction Row View Model

public struct TransactionRowViewModel: Identifiable {
    // MARK: - Public Variables

    public let id: String
    public let description: String?
    public let categoryName: String?
    public let type: TransactionType
    public let amount: Amount
    /// The catalogue icon of the category; a type or split symbol otherwise (a mic for a Siri draft
    /// without a category).
    public internal(set) var categoryIcon: String
    public let accountName: String
    /// For global-view transfers: the to-account name. Nil for everything else.
    public let secondaryAccountName: String?
    /// For global-view cross-currency transfers: the formatted to-amount (e.g. "€90.00"). Nil otherwise.
    public let formattedToAmount: String?
    /// Whether the row is a split: its parts merged into one row (``SplitRowMerger``).
    public let isGroupTransaction: Bool
    /// The split this row belongs to: a merged split row's, or a part's shown on its own (e.g. in a
    /// category drill-down); `nil` for standalone transactions.
    public let groupId: String?

    // MARK: - Calm Native list row

    /// Sign and color of the amount in the Transactions list: expenses "−" in the primary color,
    /// income "+" in green, transfers neutral. On an account's list a transfer counts as money out
    /// or in for that account.
    public let moneyKind: MoneyKind
    /// The amount without a sign ("$4.50"); cross-currency transfers add the received amount
    /// ("$100.00 → €92.00").
    public let formattedMagnitude: String
    /// "Category · Account" (or "From → To" for transfers); `nil` when there is nothing to add to
    /// the title. Drafts: "Weekly · Food & Drink" (recurring), the spoken text (Siri).
    public internal(set) var listSubtitle: String?

    // MARK: - Drafts

    /// Where a draft comes from, before its subtitle: ↻ for a recurring rule, a mic for Siri.
    public internal(set) var subtitleGlyph: MoneyRow.Glyph?
    /// A recurring draft of a rule without a fixed amount: "Any amount" stands in the amount's place.
    public internal(set) var isAnyAmount = false
    /// A recurring draft: its trailing swipe reads "Skip" (deleting it skips that occurrence).
    public internal(set) var isRecurringDraft = false
    /// A Siri draft still being interpreted: the spoken text in quotes stands in the title's place.
    public internal(set) var spokenTitle: String?
    /// The amount column stays empty: a Siri draft still being interpreted, or a draft without an
    /// account (no currency to show the amount in).
    public internal(set) var hidesAmount = false

    /// Whether the transaction has a non-empty description.
    public var hasDescription: Bool {
        guard let d = description else { return false }
        return !d.isEmpty
    }

    /// The primary title: the description when present, otherwise the category or type name, shown with lighter weight.
    public var displayTitle: String {
        if let spokenTitle { return spokenTitle }
        if hasDescription { return description ?? "" }
        if let categoryName = categoryName, !categoryName.isEmpty { return categoryName }
        return Strings.Common.typeName(type.rawValue)
    }

    // MARK: - Constructors

    public init(
        transaction: CoreDomain.Transaction,
        currencyCode: String,
        accountName: String,
        categoryName: String?,
        categoryIcon: String?,
        isSplit: Bool = false,
        selectedAccountId: String? = nil,
        secondaryAccountName: String? = nil,
        formattedToAmount: String? = nil
    ) {
        self.id = transaction.id
        self.description = transaction.description
        self.categoryName = categoryName
        self.type = transaction.type
        let signedAmount: Amount
        switch transaction.type {
        case .expense:
            signedAmount = -transaction.fromAmount
        case .income:
            signedAmount = transaction.toAmount
        case .transfer:
            if let selectedAccountId {
                if transaction.fromAccountId == selectedAccountId {
                    signedAmount = -transaction.fromAmount
                } else if transaction.toAccountId == selectedAccountId {
                    signedAmount = transaction.toAmount
                } else {
                    signedAmount = transaction.fromAmount
                }
            } else {
                signedAmount = transaction.fromAmount
            }
        }
        self.amount = signedAmount
        self.accountName = accountName
        self.secondaryAccountName = secondaryAccountName
        self.formattedToAmount = formattedToAmount
        self.isGroupTransaction = isSplit
        self.groupId = transaction.groupId

        self.moneyKind = Self.moneyKind(for: transaction, selectedAccountId: selectedAccountId)
        let magnitude = CurrencyFormatter.format(amount: signedAmount.magnitude.decimal, currencyCode: currencyCode)
        self.formattedMagnitude = formattedToAmount.map { "\(magnitude) \(Constants.arrow) \($0)" } ?? magnitude
        self.listSubtitle = Self.listSubtitle(
            type: transaction.type,
            hasDescription: !(transaction.description ?? "").isEmpty,
            categoryName: categoryName,
            accountName: accountName,
            secondaryAccountName: secondaryAccountName,
            isAccountFiltered: selectedAccountId != nil
        )

        if isSplit {
            self.categoryIcon = Icons.Transactions.split
        } else if let categoryIcon {
            self.categoryIcon = categoryIcon
        } else {
            switch transaction.type {
            case .expense:
                self.categoryIcon = Icons.Transactions.TransactionType.expense
            case .income:
                self.categoryIcon = Icons.Transactions.TransactionType.income
            case .transfer:
                self.categoryIcon = Icons.Transactions.TransactionType.transfer
            }
        }
    }

    // MARK: - Private Methods

    private static func moneyKind(for transaction: CoreDomain.Transaction, selectedAccountId: String?) -> MoneyKind {
        switch transaction.type {
        case .expense:
            return .expense
        case .income:
            return .income
        case .transfer:
            guard let selectedAccountId else { return .transfer }
            if transaction.fromAccountId == selectedAccountId { return .expense }
            if transaction.toAccountId == selectedAccountId { return .income }
            return .transfer
        }
    }

    private static func listSubtitle(
        type: TransactionType,
        hasDescription: Bool,
        categoryName: String?,
        accountName: String,
        secondaryAccountName: String?,
        isAccountFiltered: Bool
    ) -> String? {
        var parts: [String] = []
        // Without a description the category is already the title.
        if hasDescription, let categoryName, !categoryName.isEmpty {
            parts.append(categoryName)
        }
        if type == .transfer {
            if let secondaryAccountName, !secondaryAccountName.isEmpty {
                parts.append("\(accountName) \(Constants.arrow) \(secondaryAccountName)")
            } else if !accountName.isEmpty {
                        parts.append(accountName)
            }
        } else if !isAccountFiltered, !accountName.isEmpty {
                parts.append(accountName)
        }
        return parts.isEmpty ? nil : parts.joined(separator: Constants.separator)
    }

    private enum Constants {
        static let arrow = "\u{2192}"
        static let separator = " \u{00B7} "
    }
}
