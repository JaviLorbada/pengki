import Observation
import Testing

/// How many bites a clean has got to, and how often they were drawn.
@MainActor
@Observable
final class ChewedClean {
    private(set) var taken = 0
    let draws = DrawCount()

    /// The clean has got to `bites` of them.
    func reach(_ bites: Int) {
        self.taken = bites
    }

    /// Waits until nothing has been drawn for a while. The bites move for
    /// under two seconds, however late a busy Mac lets the test look; still
    /// drawing after `timeout`, they never stop.
    func settle(within timeout: Duration = .seconds(60)) async throws {
        let deadline = ContinuousClock.now + timeout
        var before = -1
        while before != self.draws.count {
            guard ContinuousClock.now < deadline else {
                Issue.record("The bites were still being drawn after \(timeout).")
                return
            }

            before = self.draws.count
            try await Task.sleep(for: .milliseconds(500))
        }
    }
}
