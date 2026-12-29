import Observation
import PengkiKit

/// The record of what was cleaned, in memory: it keeps the lines, or, as a
/// test says, refuses them or never answers.
@MainActor
@Observable
final class FakeCleanedRecord: CleanedRecording {
    enum Answer: CaseIterable {
        case keeps
        case refuses
        case never
    }

    struct Refused: Error {}

    var answer = Answer.keeps
    /// Every line it was asked to write.
    private(set) var lines: [CleanedLine] = []

    func add(_ lines: [CleanedLine]) async throws {
        self.lines += lines
        switch self.answer {
        case .keeps:
            break
        case .refuses:
            throw Refused()
        case .never:
            try await Task.sleep(for: .seconds(3600))
        }
    }
}
