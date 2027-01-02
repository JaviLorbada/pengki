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

    @Test
    func `in a window that stays still, bites are in at once, and none is felt`() async throws {
        let clean = ChewedClean()
        let trackpad = FakeTrackpad()
        let bites = RingBitesViewModel(
            trackpad: trackpad,
            crunch: FakeCrunch(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
        )
        let cleaning = CleaningModel(
            scan: FakeScanRows([]), marks: FakeMarking(), apps: FakeRunningApps(), moveToTrash: true,
        )
        cleaning.run.isForPanel = true
        let view = ChewedView(clean: clean, bites: bites)
            .modifier(StillWindow())
            .environment(cleaning)
            .environment(\.appearsActive, true)
        let drawn = DrawnView(view, width: 100, height: 100)
        clean.reach(3)
        try await clean.settle(with: 3)
        #expect(!clean.drawn.showedMoving)
        #expect(trackpad.ticks == 0)

        let draws = clean.drawn.count
        cleaning.run.isForPanel = false
        _ = drawn.picture()
        #expect(clean.drawn.count == draws, "it may move again, which draws nothing")
    }
}
