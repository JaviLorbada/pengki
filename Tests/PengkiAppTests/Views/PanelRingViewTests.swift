import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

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
}
