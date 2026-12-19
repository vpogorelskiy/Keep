import Foundation

/// What `MainTabView` does with a tapped notification.
///
/// Open its form on the Transactions tab, on top of whatever tab or sheet is open, or show the "Couldn't open
/// this transaction" toast. A tap that arrives before the tab view is on screen (a cold launch) waits for it
/// to appear, since SwiftUI drops a sheet presented that early.
struct NotificationTapNavigator {
    /// The part of `MainTabView`'s state a tap changes.
    struct Presentation: Equatable {
        var selectedTab: AppTab
        var sheet: SheetDestination?
        var showsUnavailableToast = false
    }

    // MARK: - Public Variables

    private(set) var isOnScreen = false
    /// A tap that arrived before the tab view was on screen.
    private(set) var heldTarget: NotificationTarget?

    // MARK: - Public Methods

    /// A tap: the new presentation, or `current` while it is held until the tab view appears.
    mutating func receive(
        _ target: NotificationTarget,
        current: Presentation
    ) -> Presentation {
        guard isOnScreen else {
            heldTarget = target
            return current
        }
        return Self.presentation(opening: target, from: current)
    }

    /// The tab view is on screen: opens a held tap.
    mutating func appeared(current: Presentation) -> Presentation {
        isOnScreen = true
        guard let target = heldTarget else { return current }
        heldTarget = nil
        return Self.presentation(opening: target, from: current)
    }
}

// MARK: - Private Methods

private extension NotificationTapNavigator {
    static func presentation(
        opening target: NotificationTarget,
        from current: Presentation
    ) -> Presentation {
        switch target {
        case .draft(let id):
            // Replaces any open sheet: the user asked for this one.
            Presentation(selectedTab: .transactions, sheet: .transaction(destination: .editDraft(id: id)))
        case .transaction(let id):
            Presentation(selectedTab: .transactions, sheet: .transaction(destination: .edit(id: id)))
        case .unavailable:
            Presentation(selectedTab: current.selectedTab, sheet: current.sheet, showsUnavailableToast: true)
        }
    }
}
