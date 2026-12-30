/// Sets the default currency from the device region when none was chosen yet.
public protocol SetupDefaultCurrencyIfNeededUseCase {
    func execute() async throws
}
