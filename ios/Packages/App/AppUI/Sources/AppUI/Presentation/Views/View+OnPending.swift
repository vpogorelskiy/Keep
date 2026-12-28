import SwiftUI

extension View {
    /// Hands over a value that waits to be shown: one that is there when the view appears, and each later one.
    ///
    /// What launched the app (a tapped notification, an opened file) is set before the view exists, so a plain
    /// `onChange` would miss it. `perform` clears the value it takes.
    func onPending<Value: Equatable>(
        _ value: Value?,
        perform: @escaping (Value) -> Void
    ) -> some View {
        onChange(of: value, initial: true) { _, pending in
            guard let pending else { return }
            perform(pending)
        }
    }
}
