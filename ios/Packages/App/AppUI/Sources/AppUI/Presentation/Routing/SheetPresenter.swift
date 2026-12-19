import CoreUI
import CoreUtilities
import SwiftUI

/// Opens a sheet-owned screen from anywhere below the app root.
///
/// The presented screens — transaction form, favorite form, voice input, and account
/// form — are sheets presented by `MainTabView` via a single `UniversalDestination`,
/// not stack pushes, so callers cannot reach them through their `NavigationPath`.
/// They ask for them through the environment instead:
/// `sheetPresenter(.transaction(destination: .add(prefill: nil)))`.
struct SheetPresenter {
    // MARK: - Constructors

    init(present: @escaping (SheetDestination) -> Void) {
        self.present = present
    }

    // MARK: - Public Methods

    func callAsFunction(_ destination: SheetDestination) {
        present(destination)
    }

    // MARK: - Private Variables

    private let present: (SheetDestination) -> Void
}

private struct SheetPresenterKey: EnvironmentKey {
    static var defaultValue: SheetPresenter {
        SheetPresenter { destination in
            assertionFailure("No sheet presenter installed for \(destination.id)")
            Logger.shared.error("No sheet presenter installed, dropping \(destination.id)")
        }
    }
}

extension EnvironmentValues {
    var sheetPresenter: SheetPresenter {
        get { self[SheetPresenterKey.self] }
        set { self[SheetPresenterKey.self] = newValue }
    }
}
