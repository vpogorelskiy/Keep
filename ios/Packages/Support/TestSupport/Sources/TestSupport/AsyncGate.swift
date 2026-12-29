/// Holds back whoever waits until it opens, then lets everyone through.
///
/// Stands in for slow work, such as another app's storage, without a fixed `Task.sleep`.
public actor AsyncGate {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func wait() async {
        guard !isOpen else { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    public func open() {
        isOpen = true
        waiters.forEach { $0.resume() }
        waiters = []
    }

    // MARK: - Private Variables

    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
}
