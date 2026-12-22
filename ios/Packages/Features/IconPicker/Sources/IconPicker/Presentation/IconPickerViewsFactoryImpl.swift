import IconPickerApi
import Icons
import SwiftUI

public final class IconPickerViewsFactoryImpl: IconPickerViewsFactory {
    // MARK: - Constructors

    public init(suggester: IconSuggester) {
        self.suggester = suggester
    }

    // MARK: - Public Methods

    public func buildIconPicker(
        request: IconPickerRequest,
        onConfirm: @escaping (String) -> Void,
        onClose: @escaping () -> Void
    ) -> AnyView {
        // The sheet owns its view model (`@StateObject`), so a re-render of the hosting view keeps it.
        let sheet = MainActor.assumeIsolated {
            IconPickerSheet(request: request, suggester: suggester, onConfirm: onConfirm, onClose: onClose)
        }
        return AnyView(sheet)
    }

    // MARK: - Private Variables

    private let suggester: IconSuggester
}
