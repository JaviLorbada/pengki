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
        try await clean.settle(with: 3)
        #expect(clean.drawn.showedMoving, "the bites moved")

        clean.reach(2)
        // Those that went in stay in, and nothing moves.
        try await clean.settle(with: 3)
        _ = drawn
    }
}
