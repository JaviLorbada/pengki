import SwiftUI
import Testing
@testable import PengkiApp
@testable import PengkiKit

/// The blocks in the middle of a clean: what VoiceOver finds there, and what
/// is felt when they come back on screen.
@MainActor
@Suite("Block bites view")
struct BlockBitesViewTests {
    private let trackpad = FakeTrackpad()
    private let preferences = Preferences(storage: InMemoryPreferencesStore())
    private let scan = FakeApp().scanModel()

    init() {
        self.scan.showResults([
            ItemResult(.derivedData, kilobytes: 40_000_000),
            ItemResult(.homebrew, kilobytes: 30_000_000),
        ])
    }

    private var blocks: some View {
        let overview = OverviewViewModel(
            window: FakeNavigation(.overview),
            scan: self.scan,
            cleaning: FakeCleaning(),
            totals: FakeCleaningTotals(),
            apps: FakeRunningApps(),
            preferences: self.preferences,
            finder: RecordingFileRevealer(),
            pasteboard: RecordingPasteboard(),
        )
        let bites = RingBitesViewModel(trackpad: self.trackpad, crunch: FakeCrunch(), preferences: self.preferences)
        return BlocksChartView(contrast: ChartContrast(.standard))
            .environment(overview)
            .environment(self.scan)
            .environment(bites)
            .environment(\.appearsActive, true)
    }

    @Test
    func `a block being eaten is still read, and one that has gone isn't`() {
        _ = self.scan.beginCleaning()
        self.scan.startCleaning(.derivedData, kilobytes: nil)
        self.scan.finishCleaning(.derivedData, outcome: CleanOutcome(item: .derivedData, mode: .delete))
        self.scan.startCleaning(.homebrew, kilobytes: nil)
        let group = AccessibilityTree(self.blocks, width: 700, height: 300).all.first { $0.label == "Items by size" }
        let names = group?.children.compactMap(\.label) ?? []
        #expect(names.count == 1)
        #expect(names.first?.hasPrefix(Item.homebrew.name) == true)
    }

    @Test(.enabled("Reduce Motion is off: with it on, the block fades and has no bites") {
        await MainActor.run { !Motion.reduced }
    })
    func `blocks that come back in the middle of a clean are felt from the next bite`() async {
        _ = self.scan.beginCleaning()
        self.scan.startCleaning(.derivedData, kilobytes: nil)
        self.scan.cleaningProgress(.derivedData, removedBytes: 20_000_000 * 1024)
        let drawn = DrawnView(self.blocks, width: 700, height: 300)
        // A bite moves for less than this, so one that went in again would be felt by now.
        try? await Task.sleep(for: .seconds(1))
        #expect(self.trackpad.ticks == 0, "the bites it came back to")

        self.scan.cleaningProgress(.derivedData, removedBytes: 30_000_000 * 1024)
        await Condition { self.trackpad.ticks > 0 }.met()
        _ = drawn
    }

    @Test(.enabled("Reduce Motion is off: with it on, the block fades and has no bites") {
        await MainActor.run { !Motion.reduced }
    })
    func `a block that has gone stays gone when the window is resized, and nothing is felt`() async {
        let window = ResizedBlocks()
        let drawn = DrawnView(window.showing(self.blocks), width: 900, height: 500)
        _ = self.scan.beginCleaning()
        self.scan.startCleaning(.derivedData, kilobytes: nil)
        self.scan.finishCleaning(.derivedData, outcome: CleanOutcome(item: .derivedData, mode: .delete))
        self.scan.endCleaning(warnings: [])
        await Condition { self.trackpad.ticks > 0 }.met()
        // Bites the clean got ahead by all go in within less than this.
        try? await Task.sleep(for: .seconds(1.5))
        let ticks = self.trackpad.ticks

        // It would take more mouthfuls at that size.
        window.size = CGSize(width: 900, height: 500)
        try? await Task.sleep(for: .seconds(1.5))
        #expect(self.trackpad.ticks == ticks)
        _ = drawn
    }
}

/// The room the blocks have in the window, which a test changes.
@MainActor
@Observable
private final class ResizedBlocks {
    var size = CGSize(width: 260, height: 90)

    func showing(_ blocks: some View) -> some View {
        GeometryReader { _ in
            blocks.frame(width: self.size.width, height: self.size.height)
        }
    }
}
