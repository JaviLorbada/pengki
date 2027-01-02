import AppKit
import SwiftUI
import Testing
@testable import PengkiApp
@testable import PengkiKit

/// The number in the menu bar panel's ring, as a clean changes it.
@MainActor
@Suite("Panel ring view")
struct PanelRingViewTests {
    private let app = FakeApp().app()

    private func drawn() -> DrawnView {
        let menuBar = self.app.menuBar
        return DrawnView(DrawnPanelRingView(menuBar: menuBar).environment(models: self.app), width: 100, height: 100)
    }

    /// The gray of each point in the ring's hole where the number stands.
    private func number(in view: DrawnView) throws -> [Int] {
        let image = try #require(NSBitmapImageRep(data: view.picture()))
        let scale = image.pixelsWide / 100
        return (34 * scale..<50 * scale).flatMap { y in
            (22 * scale..<78 * scale).map { x in
                Int(((image.colorAt(x: x, y: y)?.brightnessComponent ?? 0) * 255).rounded())
            }
        }
    }

    @Test
    func `the number stands in the middle as soon as a clean changes it`() throws {
        self.app.showResults([
            ItemResult(.derivedData, kilobytes: 18_900_000),
            ItemResult(.npmCache, kilobytes: 2_000_000),
        ])
        let view = self.drawn()
        let before = try self.number(in: view)
        self.app.scan.startCleaning(.derivedData, kilobytes: 18_900_000)
        self.app.scan.finishCleaningParts(.derivedData, left: ItemResult(.derivedData, kilobytes: 0), took: 18_900_000)
        let after = try self.number(in: view)
        #expect(after != before)
        let settled = try self.number(in: self.drawn())
        #expect(after == settled)
    }

    /// Whether the ring shows a piece at the bottom, in its band.
    private func hasBottom(_ view: DrawnView) throws -> Bool {
        let image = try #require(NSBitmapImageRep(data: view.picture()))
        let scale = image.pixelsWide / 100
        return (image.colorAt(x: 50 * scale, y: 95 * scale)?.saturationComponent ?? 0) > 0.2
    }

    @Test(.enabled("Reduce Motion is off: with it on, a piece fades and has no bites") {
        await MainActor.run { !Motion.reduced }
    }, arguments: [true, false])
    func `the ring closes up only once the last crumbs of a quick clean have fallen`(drawsStart: Bool) async throws {
        self.app.showResults([
            ItemResult(.derivedData, kilobytes: 18_000_000),
            ItemResult(.npmCache, kilobytes: 2_000_000),
        ])
        let view = self.drawn()
        #expect(try self.hasBottom(view))
        _ = self.app.scan.beginCleaning()
        _ = view.picture()
        self.app.scan.startCleaning(.derivedData)
        if drawsStart {
            _ = view.picture()
        }
        let end = ContinuousClock.now
        self.app.scan.finishCleaning(.derivedData, outcome: CleanOutcome(item: .derivedData, mode: .trash))
        self.app.scan.endCleaning(warnings: [])

        // Its bites go in within 0.6 seconds, and the crumbs of the last fall for 0.9.
        var gone: ContinuousClock.Instant?
        var closed: ContinuousClock.Instant?
        while closed == nil, .now - end < .seconds(60) {
            let hasBottom = try self.hasBottom(view)
            if !hasBottom {
                gone = gone ?? .now
            } else if gone != nil, .now - end > .seconds(1) {
                closed = .now
            }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(try #require(closed) - end > .seconds(1.5))
    }
}
