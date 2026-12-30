import Foundation

/// Makes a currency the default: stores it, pins it and refreshes every rate for the new base.
///
/// The single path for Settings' default picker and Currency details.
public protocol SetDefaultCurrencyUseCase: Sendable {
    /// Returns once the default is stored and pinned; a failed rate refresh is logged, not thrown,
    /// and the daily refresh retries it.
    func execute(currencyId: String) async
}
