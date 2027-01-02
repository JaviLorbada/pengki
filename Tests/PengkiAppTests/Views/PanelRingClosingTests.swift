import SwiftUI
import Testing
@testable import PengkiApp
@testable import PengkiKit

/// The menu bar panel's ring after a clean: whatever comes in between, it ends
/// as a ring that comes on screen then, with no gap and no tooth marks left.
@MainActor
@Suite("Panel ring closing up")
struct PanelRingClosingTests {
    private let app = FakeApp().app()

    init() {
        self.app.showResults([
            ItemResult(.derivedData, kilobytes: 10_000_000),
            ItemResult(.swiftpmCache, kilobytes: 6_000_000),
            ItemResult(.npmCache, kilobytes: 4_000_000),
        ])
    }

    private var scan: ScanModel {
        self.app.scan
    }

    /// The ring of `menuBar`, or of the app's.
    private func drawn(_ menuBar: MenuBarViewModel? = nil, hasBites: Bool = true, moves: Bool = true) -> DrawnView {
        DrawnView(
            DrawnPanelRingView(menuBar: menuBar ?? self.app.menuBar, hasBites: hasBites)
                .environment(models: self.app)
                .transaction { $0.disablesAnimations = !moves },
            width: 100,
            height: 100,
        )
    }

    private func clean(_ item: Item) {
        _ = self.scan.beginCleaning()
        self.scan.startCleaning(item)
        self.scan.finishCleaning(item, outcome: CleanOutcome(item: item, mode: .trash))
        self.scan.endCleaning(warnings: [])
    }

    /// The color of a ring at its right, in its picture.
    private func right(of picture: Data) throws -> NSColor? {
        let image = try #require(NSBitmapImageRep(data: picture))
        let scale = image.pixelsWide / 100
        return image.colorAt(x: 95 * scale, y: 50 * scale)
    }

    /// Waits for `ring` to look as one that comes on screen now.
    private func closes(
        _ ring: DrawnView,
        as other: DrawnView? = nil,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) async throws {
        let fresh = (other ?? self.drawn()).picture()
        // So many looks, not so long: a busy Mac draws few frames, and late.
        for _ in 0..<200 where ring.picture() != fresh {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(ring.picture() == fresh, sourceLocation: sourceLocation)
    }

    @Test
    func `after a clean it never drew running, with no bite that moves, as with Reduce Motion`() async throws {
        let scan = FakeScanResults()
        scan.tally = Tally(ordered: [
            ScanRow(.derivedData, .measured, kilobytes: 100),
            ScanRow(.npmCache, .measured, kilobytes: 50),
        ])
        let menuBar = MenuBarViewModel(results: scan)
        let ring = self.drawn(menuBar, hasBites: false)
        scan.cleansBegun = 1
        scan.tally = Tally(ordered: [
            ScanRow(.derivedData, .cleaned, kilobytes: 100, takenWhole: true),
            ScanRow(.npmCache, .measured, kilobytes: 50),
        ])
        try await self.closes(ring, as: self.drawn(menuBar, hasBites: false))
    }

    @Test(.enabled("Reduce Motion is off: with it on, a piece fades and has no bites") {
        await MainActor.run { !Motion.reduced }
    }, arguments: [true, false])
    func `only once the last crumbs of a quick clean have fallen`(drawsStart: Bool) async throws {
        self.app.showResults([
            ItemResult(.derivedData, kilobytes: 18_000_000),
            ItemResult(.swiftpmCache, kilobytes: 0),
            ItemResult(.npmCache, kilobytes: 2_000_000),
        ])
        // Without animations the ring closes in one step: before or after the crumbs.
        let ring = self.drawn(moves: false)
        _ = self.scan.beginCleaning()
        self.scan.startCleaning(.derivedData)
        if drawsStart {
            _ = ring.picture()
        }
        self.scan.finishCleaning(.derivedData, outcome: CleanOutcome(item: .derivedData, mode: .trash))
        self.scan.endCleaning(warnings: [])

        // Where the first bites go in, npm's piece shows only once the ring has closed.
        let fresh = self.drawn()
        let npm = try self.right(of: fresh.picture())
        var picture = ring.picture()
        for _ in 0..<2000 where try self.right(of: picture) != npm {
            try await Task.sleep(for: .milliseconds(10))
            picture = ring.picture()
        }
        #expect(picture == fresh.picture(), "with crumbs still falling, or never")
    }

    @Test
    func `after a clean that took nothing, drawn running or not`() async throws {
        let ring = self.drawn()
        for isDrawn in [false, true] {
            _ = self.scan.beginCleaning()
            self.scan.startCleaning(.derivedData)
            if isDrawn {
                _ = ring.picture()
            }
            self.scan.finishCleaning(.derivedData, outcome: nil)
            self.scan.endCleaning(warnings: [])
            try await self.closes(ring)
        }
    }

    @Test
    func `when the panel closes in the middle of the bites and opens again`() async throws {
        let ring = self.drawn()
        self.clean(.derivedData)
        _ = ring.picture()
        try await Task.sleep(for: .milliseconds(200))
        ring.close()
        try await Task.sleep(for: .milliseconds(200))
        ring.open()
        try await self.closes(ring)
    }

    @Test
    func `when a second clean starts before it has closed up after the first`() async throws {
        let ring = self.drawn()
        self.clean(.derivedData)
        _ = ring.picture()
        try await Task.sleep(for: .milliseconds(300))
        self.clean(.swiftpmCache)
        try await self.closes(ring)
    }

    @Test
    func `when what it took is put back before it has closed up, which counts nothing twice`() async throws {
        let ring = self.drawn()
        let before = self.app.menuBar.caches.slices()
        self.clean(.derivedData)
        _ = ring.picture()
        try await Task.sleep(for: .milliseconds(300))

        _ = self.scan.beginCleaning()
        #expect(self.app.menuBar.caches.slices(keepingCleaned: true).allSatisfy { $0.eaten == 0 })
        self.scan.putBack(.derivedData)
        self.scan.endCleaning(warnings: [])
        #expect(self.app.menuBar.caches.slices(keepingCleaned: true) == before)
        try await self.closes(ring)
    }

    @Test
    func `when a scan starts before it has closed up`() async throws {
        let fake = FakeApp()
        fake.writeFourItems()
        let app = await fake.scannedApp()
        let ring = self.drawn(app.menuBar)
        await app.menuBar.clean()
        _ = ring.picture()
        app.scan.scan()
        #expect(app.menuBar.caches.slices(keepingCleaned: true).allSatisfy { $0.eaten == 0 })
        await Condition { !app.scan.isScanning }.met()
        try await self.closes(ring, as: self.drawn(app.menuBar))
    }

    @Test
    func `after a clean of part of a row, with no tooth marks left on what stays`() async throws {
        let ring = self.drawn()
        _ = self.scan.beginCleaning()
        self.scan.startCleaning(.derivedData, kilobytes: 4_000_000)
        self.scan.finishCleaningParts(
            .derivedData,
            left: ItemResult(.derivedData, kilobytes: 6_000_000),
            took: 4_000_000,
        )
        self.scan.endCleaning(warnings: [])
        let slice = try #require(self.app.menuBar.caches.slices(keepingCleaned: true).first)
        #expect(slice.eaten > 0 && slice.eaten < slice.share, "the rest stays in the ring")
        try await self.closes(ring)
    }
}
