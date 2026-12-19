import Combine
import Foundation

/// Messages for the Recurring list from Edit Recurring, which closes as it sends them ("Couldn't
/// open this recurring transaction"). One shared instance, because the form is pushed over the list
/// and gone by the time the list shows the toast (like `CategoryDeletionFeedback`).
@MainActor
public final class RecurringRulesFeedback {
    // MARK: - Public Variables

    /// Toast messages for the list.
    public var messages: AnyPublisher<String, Never> {
        subject.eraseToAnyPublisher()
    }

    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func post(_ message: String) {
        subject.send(message)
    }

    // MARK: - Private Variables

    private let subject = PassthroughSubject<String, Never>()
}
