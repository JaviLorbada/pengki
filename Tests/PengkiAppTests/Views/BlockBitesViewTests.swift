import AppKit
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
        self.scan.cleaningProgress(.derivedData, DeleteProgress(countedBytes: 20_000_000 * 1024))
        let drawn = DrawnView(self.blocks, width: 700, height: 300)
        // A bite moves for less than this, so one that went in again would be felt by now.
        try? await Task.sleep(for: .seconds(1))
        #expect(self.trackpad.ticks == 0, "the bites it came back to")

        self.scan.cleaningProgress(.derivedData, DeleteProgress(countedBytes: 30_000_000 * 1024))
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
        window.resize(to: CGSize(width: 900, height: 500))
        try? await Task.sleep(for: .seconds(1.5))
        #expect(self.trackpad.ticks == ticks)
        _ = drawn
    }

    /// One block, so a clean of parts leaves its size as it was.
    @Test(.enabled("Reduce Motion is off: with it on, the block fades and has no bites") {
        await MainActor.run { !Motion.reduced }
    })
    func `a second clean of the same block is felt from its first bite`() async {
        self.scan.showResults([ItemResult(.homebrew, kilobytes: 0)])
        let drawn = DrawnView(self.blocks, width: 700, height: 300)
        _ = self.scan.beginCleaning()
        self.scan.startCleaning(.derivedData, kilobytes: 30_000_000)
        self.scan.finishCleaningParts(
            .derivedData,
            left: ItemResult(.derivedData, kilobytes: 10_000_000),
            took: 30_000_000,
        )
        self.scan.endCleaning(warnings: [])
        await Condition { self.trackpad.ticks > 0 }.met()
        // Bites the clean got ahead by all go in within less than this.
        try? await Task.sleep(for: .seconds(1.5))
        let ticks = self.trackpad.ticks

        // With nothing awaited between the two, as the app does.
        _ = self.scan.beginCleaning()
        self.scan.startCleaning(.derivedData, kilobytes: 5_000_000)
        await Condition { self.trackpad.ticks > ticks }.met()
        _ = drawn
    }

    /// The blocks as they first show, drawn into pixels.
    private func picture() throws -> NSBitmapImageRep {
        // On a ground too faint to count: a view that draws nothing at all
        // can come back as the last picture another test drew.
        let content = self.blocks.frame(width: 500, height: 200).background(.black.opacity(0.02))
        return try NSBitmapImageRep(cgImage: #require(ImageRenderer(content: content).cgImage))
    }

    @Test(.enabled("Reduce Motion is off: with it on, the block fades and has no bites") {
        await MainActor.run { !Motion.reduced }
    })
    func `where a block has been bitten nothing shows, not the block under the bites`() throws {
        _ = self.scan.beginCleaning()
        self.scan.startCleaning(.derivedData, kilobytes: nil)
        self.scan.cleaningProgress(.derivedData, DeleteProgress(countedBytes: 20_000_000 * 1024))
        let picture = try self.picture()
        // The biggest block comes first, beside the total and the families, and goes from its corner.
        let corner = picture.colorAt(x: 170 + 20, y: 20)
        #expect((corner?.alphaComponent ?? 1) < 0.1)
        #expect((picture.colorAt(x: 490, y: 190)?.alphaComponent ?? 0) > 0.1, "the others are there")
    }

    @Test
    func `once a clean of parts ends, what stays has no tooth marks`() throws {
        _ = self.scan.beginCleaning()
        self.scan.startCleaning(.derivedData, kilobytes: 20_000_000)
        self.scan.finishCleaningParts(
            .derivedData,
            left: ItemResult(.derivedData, kilobytes: 20_000_000),
            took: 20_000_000,
        )
        self.scan.endCleaning(warnings: [])
        let after = try self.picture()
        // The next clean forgets what the last took, so this is the chart alone.
        _ = self.scan.beginCleaning()
        self.scan.endCleaning(warnings: [])
        let alone = try self.picture()
        let points = (0..<alone.pixelsWide).flatMap { x in (0..<alone.pixelsHigh).map { (x, $0) } }
        // Text comes out a hair different the first time it is drawn, which nobody sees.
        let marked = points.count { x, y in
            let alphas = [after, alone].map { $0.colorAt(x: x, y: y)?.alphaComponent ?? 0 }
            return abs(alphas[0] - alphas[1]) > 0.05
        }
        #expect(marked == 0)
    }
}
