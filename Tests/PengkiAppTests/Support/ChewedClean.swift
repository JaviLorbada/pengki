import Observation
import Testing

/// How many bites a clean has got to, and what was drawn of them.
@MainActor
@Observable
final class ChewedClean {
    private(set) var taken = 0
    let drawn = DrawnBites()

    /// The clean has got to `bites` of them.
    func reach(_ bites: Int) {
        self.taken = bites
    }

    /// Waits until `bites` have been drawn in, and then nothing for a while.
    /// The bites move for under two seconds, but a busy Mac may draw few of
    /// their frames, and late; still drawing after `timeout`, they never stop.
    func settle(with bites: Int, within timeout: Duration = .seconds(120)) async throws {
        let deadline = ContinuousClock.now + timeout
        var before = -1
        while before != self.drawn.count || self.drawn.bitesIn != bites {
            guard ContinuousClock.now < deadline else {
                Issue.record("After \(timeout), \(self.drawn.bitesIn) of \(bites) bites were in, or still being drawn.")
                return
            }

            before = self.drawn.count
            try await Task.sleep(for: .milliseconds(500))
        }
    }
}
