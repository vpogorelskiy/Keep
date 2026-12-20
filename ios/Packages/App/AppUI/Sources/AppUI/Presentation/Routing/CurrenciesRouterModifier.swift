import CurrenciesApi
import FactoryKit
import SwiftUI

struct CurrenciesRouterModifier: ViewModifier {
    init(path: Binding<NavigationPath>) {
        _path = path
    }

    func body(content: Content) -> some View {
        content
            .navigationDestination(for: CurrenciesDestination.self) { destination in
                switch destination {
                case .detail(let currency):
                    deps.currenciesViewsFactory.buildCurrencyDetailsView(currency: currency)
                }
            }
    }

    @Binding private var path: NavigationPath

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}

extension View {
    func currenciesRouter(path: Binding<NavigationPath>) -> some View {
        modifier(CurrenciesRouterModifier(path: path))
    }
}

