import Observation
import PengkiKit
import Testing

/// The record of what was cleaned, in memory: it keeps the lines, or, as a
/// test says, refuses them or doesn't answer until told otherwise. A test can
/// add the tool's lines.
@MainActor
@Observable
final class FakeCleanedRecord: CleanedStore {
    enum Answer: CaseIterable {
        case keeps
        case refuses
        case never
    }

    struct Refused: Error {}

    var answer = Answer.keeps
    /// Every line it was asked to write.
    var lines: [CleanedLine] = []
    /// How many times it was read.
    private(set) var reads = 0
    /// Which of those gets no answer while this is its number, the first being 1.
    var heldRead: Int?

    func add(_ lines: [CleanedLine]) async throws {
        self.lines += lines
        try await self.answered()
    }

    /// Answers with the lines there were when it was asked.
    func load() async throws -> CleanedHistory {
        self.reads += 1
        let read = self.reads
        let history = CleanedHistory(lines: self.lines)
        await Condition { self.heldRead != read }.met()
        try await self.answered()
        return history
    }

    private func answered() async throws {
        switch self.answer {
        case .keeps:
            break
        case .refuses:
            throw Refused()
        case .never:
            for await _ in Observations.untilFinished({ self.answer == .never ? .next(()) : .finish }) {}
        }
    }
}
