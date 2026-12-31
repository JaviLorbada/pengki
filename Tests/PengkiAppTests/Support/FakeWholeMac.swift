import Observation
@testable import PengkiApp
@testable import PengkiKit

/// A Mac whose big things a test names. Each look keeps the folders it was
/// told to leave out, and waits until the test answers it.
@MainActor
@Observable
final class FakeWholeMac: WholeMac {
    private(set) var looks: [Set<String>] = []
    private var answers: [CheckedContinuation<LargeThings?, Never>] = []

    func largeThings(besides listed: Set<String>) async -> LargeThings? {
        self.looks.append(listed)
        return await withCheckedContinuation { self.answers.append($0) }
    }

    /// Ends a look, the first unless another is named: nil as a cancelled one ends.
    func end(look: Int = 0, _ things: LargeThings?) {
        self.answers[look].resume(returning: things)
    }
}
