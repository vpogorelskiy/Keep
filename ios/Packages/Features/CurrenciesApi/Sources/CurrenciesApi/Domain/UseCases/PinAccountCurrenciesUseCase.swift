import Foundation

/// Pins the currencies of accounts it hasn't seen before. An account seen earlier with the same
/// currency doesn't pin again, so a manual Unpin sticks until a new account (or a currency change)
/// uses that currency (decision 0029).
@MainActor
public protocol PinAccountCurrenciesUseCase: AnyObject {
    /// Watches all accounts (created here, edited, or arriving through sync) from now on. Called from
    /// `AppLaunchTasks.run()`; later calls do nothing.
    func start()
}
