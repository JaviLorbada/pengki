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
    /// their frames, and late. Still drawing after so many looks, each half a
    /// second or more after the last, they never stop.
    func settle(with bites: Int) async throws {
        var before = -1
        for _ in 0..<240 where before != self.drawn.count || self.drawn.bitesIn != bites {
            before = self.drawn.count
            try await Task.sleep(for: .milliseconds(500))
        }
        #expect(before == self.drawn.count, "still being drawn")
        #expect(self.drawn.bitesIn == bites)
    }
}
