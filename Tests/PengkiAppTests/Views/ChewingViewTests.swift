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
        clean.reach(3)
        try await clean.settle()
        #expect(clean.draws.count > 3, "the bites moved")

        clean.reach(2)
        // Drawn once more at most, for the change itself.
        try await Task.sleep(for: .milliseconds(500))
        let draws = clean.draws.count
        try await Task.sleep(for: .milliseconds(500))
        #expect(clean.draws.count == draws)
        _ = drawn
    }
}
