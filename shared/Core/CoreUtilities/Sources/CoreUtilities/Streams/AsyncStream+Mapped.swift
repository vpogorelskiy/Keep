public extension AsyncStream where Element: Sendable {
    /// Returns a stream of this stream's values, each passed through `transform` when it is read.
    ///
    /// It adds no buffer and no task: how unread values are kept is up to this stream, and cancelling the
    /// reading task ends both. Read either this stream or the returned one, not both.
    func mapped<Mapped>(_ transform: @escaping @Sendable (Element) -> Mapped) -> AsyncStream<Mapped> {
        AsyncStream<Mapped> {
            var iterator = self.makeAsyncIterator()
            return await iterator.next().map(transform)
        }
    }
}
