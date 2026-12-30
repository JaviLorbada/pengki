import Observation
@testable import PengkiApp

/// The question about quitting during a clean, answered by a test.
@MainActor
@Observable
final class FakeQuitAsker: QuitAsking {
    /// What the question says, while it is asked.
    private(set) var prompt: QuitPrompt?
    private(set) var timesAsked = 0
    private var waiting: CheckedContinuation<QuitAnswer?, Never>?

    func ask(_ prompt: QuitPrompt) async -> QuitAnswer? {
        self.timesAsked += 1
        return await withCheckedContinuation {
            self.waiting = $0
            self.prompt = prompt
        }
    }

    func update(_ prompt: QuitPrompt) {
        self.prompt = prompt
    }

    func takeBack() {
        self.answer(nil)
    }

    func answer(_ answer: QuitAnswer?) {
        self.prompt = nil
        self.waiting?.resume(returning: answer)
        self.waiting = nil
    }
}
