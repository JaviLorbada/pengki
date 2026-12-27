import PengkiKit

extension ScanRows {
    /// Runs a clean with `item`'s row counting down as it reports. The
    /// removal reports from several threads; the row shows the latest count
    /// about ten times a second.
    func countingDown<Outcome>(
        _ item: Item,
        _ clean: (@escaping @Sendable (Int64) -> Void) async -> Outcome,
    ) async -> Outcome {
        let (removed, reporter) = AsyncStream.makeStream(of: Int64.self, bufferingPolicy: .bufferingNewest(1))
        let counter = Task {
            for await bytes in removed {
                // Once stopped, the stream still hands over its last count: too
                // late for this item, and what the next clean would start from.
                guard !Task.isCancelled else {
                    break
                }

                self.cleaningProgress(item, removedBytes: bytes)
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        let outcome = await clean { reporter.yield($0) }
        reporter.finish()
        counter.cancel()
        return outcome
    }
}
