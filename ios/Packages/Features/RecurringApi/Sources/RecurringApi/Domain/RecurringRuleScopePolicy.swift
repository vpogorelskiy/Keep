import CoreDomain
import Foundation

/// Which scope (`RecurringRule.Scope`) a recurring rule gets (ADR 0041). It follows
/// "Create as", in every storage mode; there is no separate choice:
///
/// - Draft (`addAutomatically == false`) ⇒ private: this device only. Drafts stay personal (ADR 0037),
///   so no member's draft vanishes because another member confirmed or skipped it.
/// - Transaction (`addAutomatically == true`) ⇒ shared: in the document, so every device writes the
///   same transaction.
///
/// `RecurringRule.validate()` refuses a rule whose scope doesn't match, so every save sets it from here.
public enum RecurringRuleScopePolicy {
    // MARK: - Public Methods

    /// The scope a rule with this "Create as" is saved with.
    public static func scope(addAutomatically: Bool) -> RecurringRule.Scope {
        addAutomatically ? .shared : .private
    }
}
