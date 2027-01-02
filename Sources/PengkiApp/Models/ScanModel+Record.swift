import PengkiKit

/// Writing down what a clean, a Put Back or a move of a big thing took, which
/// a quit waits for.
extension ScanModel {
    var isWritingRecord: Bool {
        self.writer?.isWriting ?? false
    }

    func write(after change: () async -> CleanedLine?) async {
        guard let writer else {
            // Without a record, it still moves.
            _ = await change()
            return
        }

        await writer.write(after: change)
    }
}
