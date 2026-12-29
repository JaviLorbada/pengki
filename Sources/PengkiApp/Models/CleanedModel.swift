import Observation
import PengkiKit

/// The record of what was cleaned, as the app has it in memory. What the app
/// cleans is written through it, so it reads the record again after each line.
@MainActor
@Observable
final class CleanedModel: CleanedReading, CleanedRecording {
    private(set) var history: CleanedHistory?
    private(set) var isUnreadable = false
    private(set) var unwritten = 0
    @ObservationIgnored private let store: any CleanedStore
    /// The number of the last read to start. One that started before it and
    /// ends after it changes nothing.
    @ObservationIgnored private var latestRead = 0

    init(store: any CleanedStore) {
        self.store = store
    }

    func add(_ lines: [CleanedLine]) async throws {
        do {
            try await self.store.add(lines)
        } catch {
            self.unwritten += lines.count
            throw error
        }
        await self.refresh()
    }

    func refresh() async {
        self.latestRead += 1
        let read = self.latestRead
        let history = try? await self.store.load()
        guard read == self.latestRead else {
            return
        }

        self.history = history
        self.isUnreadable = history == nil
    }
}
