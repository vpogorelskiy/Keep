/// Runs asynchronous operations one at a time, in the order they arrive.
actor SerialAccess {
    // MARK: - Public Methods

    func run<T>(_ operation: () async throws -> T) async rethrows -> T {
        await acquire()
        defer { release() }
        return try await operation()
    }

    /// Runs the operation now, or returns `nil` when another one is running.
    func runIfIdle<T>(_ operation: () async throws -> T) async rethrows -> T? {
        guard !isBusy else { return nil }
        isBusy = true
        defer { release() }
        return try await operation()
    }

    // MARK: - Private Variables

    private var isBusy = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
}

// MARK: - Private Methods

private extension SerialAccess {
    func acquire() async {
        guard isBusy else {
            isBusy = true
            return
        }
        await withCheckedContinuation { waiters.append($0) }
    }

    /// Hands the access straight to the next waiter, so nobody can get in between.
    func release() {
        guard !waiters.isEmpty else {
            isBusy = false
            return
        }
        waiters.removeFirst().resume()
    }
}
