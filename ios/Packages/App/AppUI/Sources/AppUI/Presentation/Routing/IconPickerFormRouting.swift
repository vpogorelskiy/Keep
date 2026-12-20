import CoreUI
import FactoryKit
import IconPickerApi
import Icons
import SwiftUI

/// Handles a form's actions: the "select icon" action opens the icon picker as a sheet, every other
/// action is pushed. The sheet is modal because it has its own ✕ and ✓, so a choice is never applied
/// by navigating back (ADR 0030).
struct IconPickerFormRoutingModifier: ViewModifier {
    // MARK: - Constructors

    init(
        path: Binding<NavigationPath>,
        isSelectIconAction: @escaping (any ViewAction) -> Bool,
        makeRequest: @escaping ([String]) -> IconPickerRequest,
        onConfirm: @escaping (String) -> Void
    ) {
        _path = path
        self.isSelectIconAction = isSelectIconAction
        self.makeRequest = makeRequest
        self.onConfirm = onConfirm
    }

    // MARK: - UI Structure

    func body(content: Content) -> some View {
        content
            .actionHandler { action in
                if isSelectIconAction(action) {
                    request = makeRequest(getRecentIconsUseCase.execute())
                } else {
                    path.append(action)
                }
            }
            .sheet(item: $request) { request in
                deps.iconPickerViewsFactory.buildIconPicker(
                    request: request,
                    onConfirm: { iconId in
                        onConfirm(iconId)
                        self.request = nil
                    },
                    onClose: { self.request = nil }
                )
            }
    }

    // MARK: - Private Variables

    @Binding private var path: NavigationPath
    @State private var request: IconPickerRequest?
    @Injected(\.getRecentIconsUseCase)
    private var getRecentIconsUseCase: GetRecentIconsUseCase
    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
    private let isSelectIconAction: (any ViewAction) -> Bool
    private let makeRequest: ([String]) -> IconPickerRequest
    private let onConfirm: (String) -> Void
}

extension View {
    func iconPickerFormRouting(
        path: Binding<NavigationPath>,
        isSelectIconAction: @escaping (any ViewAction) -> Bool,
        makeRequest: @escaping ([String]) -> IconPickerRequest,
        onConfirm: @escaping (String) -> Void
    ) -> some View {
        modifier(
            IconPickerFormRoutingModifier(
                path: path,
                isSelectIconAction: isSelectIconAction,
                makeRequest: makeRequest,
                onConfirm: onConfirm
            )
        )
    }
}
