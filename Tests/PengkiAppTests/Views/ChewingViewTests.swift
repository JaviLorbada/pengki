import SwiftUI
import Testing
@testable import PengkiApp

/// When the bites redraw: only while one moves.
@MainActor
@Suite("Chewing view")
struct ChewingViewTests {
    @Test
    func `it stops redrawing when fewer bites go than it had, as when a part couldn't`() async throws {
        let clean = ChewedClean()
        let bites = RingBitesViewModel(
            trackpad: FakeTrackpad(),
            crunch: FakeCrunch(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
        )
        let drawn = DrawnView(ChewedView(clean: clean, bites: bites), width: 100, height: 100)
        clean.taken = 3
        try await clean.settle()
        #expect(clean.draws.count > 3, "the bites moved")

        clean.taken = 2
        // Drawn once more at most, for the change itself.
        try await Task.sleep(for: .milliseconds(500))
        let draws = clean.draws.count
        try await Task.sleep(for: .milliseconds(500))
        #expect(clean.draws.count == draws)
        _ = drawn
    }
}

/// How many bites a clean has got to, and how often they were drawn.
@MainActor
@Observable
private final class ChewedClean {
    var taken = 0
    let draws = DrawCount()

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

/// Counts what a Canvas draws. Not observed, or counting would draw again.
@MainActor
private final class DrawCount {
    private(set) var count = 0

    func add() {
        self.count += 1
    }
}

private struct ChewedView: View {
    let clean: ChewedClean
    let bites: RingBitesViewModel

    var body: some View {
        ChewingView(taken: self.clean.taken, chews: BiteChews(), bites: self.bites) { _, _, _, _, _ in
            self.clean.draws.add()
        }
    }
}
