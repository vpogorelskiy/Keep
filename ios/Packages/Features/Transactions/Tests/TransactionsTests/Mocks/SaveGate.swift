import CoreDomain
import TransactionsApi

/// Holds a save until `open()`, to look at the form while it is saving.
@MainActor
final class SaveGate {
    // MARK: - Public Variables

    private(set) var isHolding = false

    // MARK: - Public Methods

    func hold() async {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            isHolding = true
        }
    }

    func open() {
        isHolding = false
        continuation?.resume()
        continuation = nil
    }

    // MARK: - Private Variables

    private var continuation: CheckedContinuation<Void, Never>?
}

struct GatedCreateTransactionUseCase: CreateTransactionUseCase {
    let gate: SaveGate

    func execute(transaction: Transaction) async throws {
        await gate.hold()
    }
}

struct GatedSaveGroupTransactionUseCase: SaveGroupTransactionUseCase {
    let gate: SaveGate

    func execute(
        groupId: String,
        parts: [Transaction],
        isEditing: Bool
    ) async throws {
        await gate.hold()
    }
}
