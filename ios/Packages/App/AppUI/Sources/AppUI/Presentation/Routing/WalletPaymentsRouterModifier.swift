import Assets
import CoreDomain
import CoreUI
import FactoryKit
import Observation
import SwiftUI
import WalletPaymentsApi

/// Resolves `WalletPaymentsDestination` (Apple Pay › Merchants) inside the Settings sheet. A
/// merchant's row pushes the shared category picker (expense categories); the choice goes back
/// through the screen's `MerchantCategoriesContext`.
struct WalletPaymentsRouterModifier: ViewModifier {
    // MARK: - Constructors

    init(path: Binding<NavigationPath>) {
        _path = path
    }

    // MARK: - Public Methods

    func body(content: Content) -> some View {
        content
            .navigationDestination(for: WalletPaymentsDestination.self) { destination in
                switch destination {
                case .merchants:
                    MerchantCategoriesHost(path: $path)
                }
            }
    }

    // MARK: - Private Variables

    @Binding private var path: NavigationPath
}

// MARK: - MerchantCategoriesHost

/// Keeps the factory-built Merchants screen (view and view model) for as long as it is pushed.
///
/// The destination closure runs again whenever Settings redraws, and a new view model would stop receiving
/// the picker's choice.
private struct MerchantCategoriesHost: View {
    // MARK: - Constructors

    init(path: Binding<NavigationPath>) {
        _path = path
    }

    // MARK: - UI Structure

    var body: some View {
        holder.result.view
            .actionHandler { action in
                guard let action = action as? WalletPaymentsActions,
                      case .changeMerchantCategory = action else { return }
                path.append(action)
            }
            .navigationDestination(for: WalletPaymentsActions.self) { action in
                if case let .changeMerchantCategory(merchantId, _) = action {
                    pickerScreens.categorySelectionScreen(
                        title: Strings.Common.category,
                        filteredBy: .expense,
                        shortcutType: .expense
                    ) { categoryId in
                        holder.result.context.setCategory(categoryId, forMerchantId: merchantId)
                        path.removeLastIfPresent()
                    }
                }
            }
    }

    // MARK: - Private Variables

    @State private var holder = MerchantCategoriesHolder()
    @Binding private var path: NavigationPath

    private var pickerScreens: FormPickerScreens { FormPickerScreens(path: $path) }
}

/// The screen built once per push.
@MainActor
@Observable
private final class MerchantCategoriesHolder {
    // MARK: - Public Variables

    let result: MerchantCategoriesViewResult

    // MARK: - Constructors

    init(factory: WalletPaymentsViewsFactory = Container.shared.appUIDeps().walletPaymentsViewsFactory) {
        result = factory.buildMerchantCategoriesView()
    }
}

extension View {
    func walletPaymentsRouter(path: Binding<NavigationPath>) -> some View {
        modifier(WalletPaymentsRouterModifier(path: path))
    }
}
