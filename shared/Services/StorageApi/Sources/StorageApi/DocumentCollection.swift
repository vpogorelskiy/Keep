import Foundation

/// A root collection of the synced document.
///
/// Raw values are the document's root keys, which are also the entity type names
/// (`String(describing: T.self)`). They are part of the file format and must not change.
public enum DocumentCollection: String, CaseIterable, Sendable {
    case account = "Account"
    case budgetLine = "BudgetLine"
    case spendingCategory = "SpendingCategory"
    case transaction = "Transaction"
    /// Shared recurring rules (`RecurringRule` with `scope == .shared`). Added after the first release:
    /// older documents get the map when opened, so reads merge conflicting maps of this key.
    case recurringRule = "RecurringRule"
    /// Apple Pay merchant → category mappings. Added after documents existed, like `recurringRule`, so
    /// reads merge conflicting maps of this key.
    case merchantCategory = "MerchantCategory"

    /// The collection entities of `entityType` are stored in, or nil when it isn't one.
    public init?(entityType: Any.Type) {
        self.init(rawValue: String(describing: entityType))
    }
}
