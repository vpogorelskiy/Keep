import AppUI
import DevTools
import Factory
import RecurringApi

/// Registered in `autoRegister()`.
struct ContainerDevToolsDeps: DevToolsDeps {
    func generateRecurringOccurrences() async {
        await Container.shared.recurringOccurrencesService().runNow()
    }

    func retryDocumentOpen() async {
        _ = await Container.shared.documentOpenCoordinator().retry()
    }
}
