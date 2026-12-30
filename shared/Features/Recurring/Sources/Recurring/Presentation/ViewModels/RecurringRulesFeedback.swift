import CoreUtilities
import Foundation

/// Messages for the Recurring list from Edit Recurring, which closes as it sends them ("Couldn't
/// open this recurring transaction").
///
/// One shared instance, because the form is pushed over the list and gone by the time the list shows the
/// toast. The list doesn't read while the form covers it, so a message waits here until it is taken.
@MainActor
public final class RecurringRulesFeedback {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func post(_ message: String) {
        waiting.send(message)
    }

    /// Yields once at once and again whenever a message is posted or taken, for a reader that then calls
    /// ``takeMessage()``.
    public func changes() -> AsyncStream<Void> {
        waiting.updates().mapped { _ in }
    }

    /// Returns the waiting message and removes it, so it is shown once.
    public func takeMessage() -> String? {
        guard let message = waiting.value else { return nil }
        waiting.send(nil)
        return message
    }

    // MARK: - Private Variables

    private let waiting = ValueBroadcast<String?>(nil)
}
