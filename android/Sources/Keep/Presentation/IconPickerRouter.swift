import CoreUI
import FactoryKit
import IconPickerApi
import Icons
import SwiftUI

extension View {
    /// Handles a form's actions: the one that asks for an icon opens the icon picker as a sheet, the others are pushed.
    func iconPickerFormRouter(
        path: Binding<NavigationPath>,
        isSelectIconAction: @escaping (any ViewAction) -> Bool,
        makeRequest: @escaping ([String]) -> IconPickerRequest,
        onConfirm: @escaping (String) -> Void
    ) -> some View {
        modifier(
            IconPickerFormRouterModifier(
                path: path,
                isSelectIconAction: isSelectIconAction,
                makeRequest: makeRequest,
                onConfirm: onConfirm
            )
        )
    }
}

/// Android's counterpart of AppUI's `IconPickerFormRoutingModifier` (ADR 0084).
struct IconPickerFormRouterModifier: ViewModifier {
    // MARK: - Public Variables

    @Binding var path: NavigationPath
    let isSelectIconAction: (any ViewAction) -> Bool
    let makeRequest: ([String]) -> IconPickerRequest
    let onConfirm: (String) -> Void

    // MARK: - Public Methods

    func body(content: Content) -> some View {
        content
            .actionHandler { action in
                if isSelectIconAction(action) {
                    request = makeRequest(Container.shared.getRecentIconsUseCase().execute())
                } else {
                    path.append(action)
                }
            }
            .sheet(item: $request) { request in
                Container.shared.iconPickerViewsFactory().buildIconPicker(
                    request: request,
                    onConfirm: { iconId in
                        onConfirm(iconId)
                        self.request = nil
                    },
                    onClose: { self.request = nil }
                )
                .sheetEdgeBackground()
            }
    }

    // MARK: - Private Variables

    @State private var request: IconPickerRequest?
}
