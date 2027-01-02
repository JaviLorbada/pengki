import Observation
import os
import PengkiKit

/// Writes down what was cleaned while the app goes on: only a quit waits for
/// it. A record that can't be written is only logged.
@MainActor
@Observable
final class RecordWriter {
    /// How many writes haven't ended.
    private var unended = 0
    @ObservationIgnored private let record: any CleanedRecording

    init(record: any CleanedRecording) {
        self.record = record
    }

    var isWriting: Bool {
        self.unended > 0
    }

    func write(_ lines: [CleanedLine]) {
        self.unended += 1
        Task {
            do {
                try await self.record.add(lines)
            } catch {
                Logger(subsystem: ProductInfo.bundleIdentifier, category: "Clean")
                    .error("Couldn't write down what was cleaned: \(String(describing: error))")
            }
            self.unended -= 1
        }
    }

    /// Runs `change`, and writes down the line it answers, if any. It counts
    /// as writing from the start: a quit that comes once something moved, and
    /// before its line is here, would leave it out.
    func write(after change: () async -> CleanedLine?) async {
        self.unended += 1
        if let line = await change() {
            self.write([line])
        }
        self.unended -= 1
    }
}
