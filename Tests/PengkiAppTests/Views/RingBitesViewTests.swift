import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// What the bites draw as the ring comes on screen, after a clean or in the
/// middle of one: back from another screen, or from the blocks.
@MainActor
@Suite("Ring bites view")
struct RingBitesViewTests {
    private let scan = FakeScanResults()

    /// How much of the ring's square the bites cover as it first shows, from 0 to 1.
    private func covered() throws -> Double {
        let overview = OverviewViewModel(
            window: FakeNavigation(.overview),
            scan: self.scan,
            cleaning: FakeCleaning(),
            totals: FakeCleaningTotals(),
            apps: FakeRunningApps(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            finder: RecordingFileRevealer(),
            pasteboard: RecordingPasteboard(),
        )
        let renderer = ImageRenderer(
            content: RingBitesView(contrast: ChartContrast(.standard), innerRatio: 0.75)
                .environment(overview)
                .frame(width: 100, height: 100),
        )
        let image = try #require(renderer.cgImage)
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
}
