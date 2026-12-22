#if !os(Android)
import SwiftUI

/// Shows a `Toast` on the app root, below every sheet. Use it when a sheet closes itself and the
/// message must outlive it (e.g. "Couldn't open this transaction"): call the presenter, then
/// dismiss. Installed by the app root (`MainTabView`); without it the toast is dropped.
public struct ToastPresenter {
    // MARK: - Constructors

    public init(present: @escaping (Toast) -> Void) {
        self.present = present
    }

    // MARK: - Public Methods

    public func callAsFunction(_ toast: Toast) {
        present(toast)
    }

    // MARK: - Private Variables

    private let present: (Toast) -> Void
}

private struct ToastPresenterKey: EnvironmentKey {
    static var defaultValue: ToastPresenter {
        ToastPresenter { _ in }
    }
}

public extension EnvironmentValues {
    var toastPresenter: ToastPresenter {
        get { self[ToastPresenterKey.self] }
        set { self[ToastPresenterKey.self] = newValue }
    }
}
#endif
