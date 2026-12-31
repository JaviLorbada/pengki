import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// What the bites draw as the ring comes on screen, after a clean or in the
/// middle of one: back from another screen, or from the blocks; and which of
/// them are felt.
@MainActor
@Suite("Ring bites view")
struct RingBitesViewTests {
    private let scan = FakeScanResults()
    private let trackpad = FakeTrackpad()

    /// The bites over a ring 100 points across, in the window in front.
    private var bites: some View {
        self.bites(of: self.scan)
    }

    private func bites(of scan: any ScanResults, scale: Double = 1) -> some View {
        let preferences = Preferences(storage: InMemoryPreferencesStore())
        let overview = OverviewViewModel(
            window: FakeNavigation(.overview),
            scan: scan,
            cleaning: FakeCleaning(),
            totals: FakeCleaningTotals(),
            apps: FakeRunningApps(),
            preferences: preferences,
            finder: RecordingFileRevealer(),
            pasteboard: RecordingPasteboard(),
        )
        return RingBitesView(
            contrast: ChartContrast(.standard),
            innerRatio: 0.75,
            scale: scale,
            look: { (color: Palette.color($0), alpha: 1) },
            meal: { overview.meal },
        )
        .environment(RingBitesViewModel(trackpad: self.trackpad, crunch: FakeCrunch(), preferences: preferences))
        .environment(\.appearsActive, true)
        .frame(width: 100, height: 100)
    }

    /// How much of the ring's square the bites cover as it first shows, from 0 to 1.
    private func covered(scale: Double = 1) throws -> Double {
        // On a ground too faint to count: a view that draws nothing at all
        // can come back as the last picture another test drew.
        let content = self.bites(of: self.scan, scale: scale).background(.black.opacity(0.02))
        let image = try #require(ImageRenderer(content: content).cgImage)
        let bitmap = NSBitmapImageRep(cgImage: image)
        let points = (0..<image.width).flatMap { x in (0..<image.height).map { (x, $0) } }
        let drawn = points.count { (bitmap.colorAt(x: $0.0, y: $0.1)?.alphaComponent ?? 0) > 0.1 }
        return Double(drawn) / Double(points.count)
    }

    @Test
    func `a ring that comes back after a clean draws nothing of what the clean took`() throws {
        self.scan.tally = Tally(ordered: [ScanRow(.derivedData, .cleaned, kilobytes: 100, takenWhole: true)])
        #expect(try self.covered() == 0)
    }

    @Test
    func `a ring that comes back after a clean of parts draws nothing over what stayed`() throws {
        let left = ItemResult(.derivedData, kilobytes: 60)
        let row = ScanRow(.derivedData, .measured, kilobytes: 100).startingClean(of: 40)
        self.scan.tally = Tally(ordered: [row.finishingParts(left: left, took: 40)])
        #expect(try self.covered() == 0)
    }

    @Test(.enabled("Reduce Motion is off: with it on, the segment fades and has no bites") {
        await MainActor.run { !Motion.reduced }
    })
    func `a ring that comes back in the middle of a clean draws only what is left`() throws {
        let going = ScanRow(.derivedData, .cleaning, kilobytes: 100, takenWhole: true)
        self.scan.tally = Tally(ordered: [going], isCleaning: true)
        let whole = try self.covered()
        self.scan.removed = [.derivedData: 80 * 1024]
        let left = try self.covered()
        #expect(left > 0)
        #expect(left < whole / 2)
    }

    @Test
    func `bites drawn smaller leave the ring its size`() throws {
        let going = ScanRow(.derivedData, .cleaning, kilobytes: 100, takenWhole: true)
        self.scan.tally = Tally(ordered: [going], isCleaning: true)
        #expect(try abs(self.covered(scale: 0.42) - self.covered()) < 0.03)
    }

    @Test(.enabled("Reduce Motion is off: with it on, the segment fades and has no bites") {
        await MainActor.run { !Motion.reduced }
    })
    func `a ring that comes back in the middle of a clean is felt from its next bite`() async {
        let going = ScanRow(.derivedData, .cleaning, kilobytes: 100, takenWhole: true)
        self.scan.tally = Tally(ordered: [going], isCleaning: true)
        self.scan.removed = [.derivedData: 50 * 1024]
        let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: self.bites)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        // A bite moves for less than this, so one that went in again would be felt by now.
        try? await Task.sleep(for: .seconds(1))
        #expect(self.trackpad.ticks == 0, "the bites it came back to")

        self.scan.removed = [.derivedData: 60 * 1024]
        await Condition { self.trackpad.ticks > 0 }.met()
    }

    @Test(.enabled("Reduce Motion is off: with it on, the segment fades and has no bites") {
        await MainActor.run { !Motion.reduced }
    })
    func `a second clean of the same item is felt from its first bite`() async {
        let scan = FakeApp().scanModel()
        scan.showResults(scan.scanOrder.map { ItemResult($0, kilobytes: $0 == .derivedData ? 100 : 0) })
        let drawn = DrawnView(self.bites(of: scan), width: 100, height: 100)
        _ = scan.beginCleaning()
        scan.startCleaning(.derivedData, kilobytes: 60)
        scan.finishCleaningParts(.derivedData, left: ItemResult(.derivedData, kilobytes: 40), took: 60)
        scan.endCleaning(warnings: [])
        await Condition { self.trackpad.ticks > 0 }.met()
        // Bites the clean got ahead by all go in within less than this.
        try? await Task.sleep(for: .seconds(1.5))
        let ticks = self.trackpad.ticks

        // With nothing awaited between the two, as the app does.
        _ = scan.beginCleaning()
        scan.startCleaning(.derivedData, kilobytes: 30)
        await Condition { self.trackpad.ticks > ticks }.met()
        _ = drawn
    }
}
