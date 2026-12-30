import Foundation
import CurrenciesApi

final class MockGetCurrenciesUseCase: GetCurrenciesUseCase {
    var currenciesToReturn: [Currency] = []

    func execute() async throws -> [Currency] {
        currenciesToReturn
    }
}
