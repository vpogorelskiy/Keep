import CoreUI
import FactoryKit
import Observation
import SettingsApi
import SwiftUI

/// The Settings sheet opened by the gear button on every tab.
///
/// Hosts the Settings list and everything the old side menu reached (Categories,
/// Currencies, Tags, About) plus Recurring and Apple Pay › Merchants, which push inside the sheet's own
/// navigation stack.
struct SettingsSheet: View {
    // MARK: - UI Structure

    var body: some View {
        BaseNavigationScreen(leadingButtonStyle: .close) { path in
            settingsList.result.view
                .navigationActionHandler(path)
                .settingsRouter(path: path, context: settingsList.result.context)
                .categoriesRouter(path: path)
                .accountsRouter(path: path)
                .transactionsRouter(path: path)
                .currenciesRouter(path: path)
                .recurringRulesRouter(path: path)
                .walletPaymentsRouter(path: path)
                .aboutRouter(path: path)
        }
        .presentationDetents([.large])
    }

    // MARK: - Private Variables

    /// Built once per presentation.
    ///
    /// The content closure above runs again on every redraw of the sheet, and building the list there gave
    /// each redraw a new view model.
    @State private var settingsList = SettingsListHolder()
}

// MARK: - SettingsListHolder

/// Keeps the factory-built Settings list (view and view model) for the life of the sheet.
@MainActor
@Observable
private final class SettingsListHolder {
    // MARK: - Public Variables

    let result: SettingsViewResult

    // MARK: - Constructors

    init(factory: SettingsViewsFactory = Container.shared.appUIDeps().settingsViewsFactory) {
        result = factory.buildSettingsListView()
    }
}
