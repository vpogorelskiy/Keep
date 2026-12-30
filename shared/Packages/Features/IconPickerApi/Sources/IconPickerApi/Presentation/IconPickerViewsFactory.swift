import SwiftUI

/// Builds the icon picker for AppUI's form routers.
public protocol IconPickerViewsFactory {
    /// The "Choose Icon" sheet. Present it with `.sheet`; it sets its own detent and background.
    /// - Parameters:
    ///   - onConfirm: Called with the selected icon id when the user taps ✓.
    ///   - onClose: Called when the user taps ✕; the form's icon doesn't change.
    func buildIconPicker(
        request: IconPickerRequest,
        onConfirm: @escaping (String) -> Void,
        onClose: @escaping () -> Void
    ) -> AnyView
}
