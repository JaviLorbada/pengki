import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

@Suite("Bite shapes")
struct BiteShapeTests {
    /// A quarter of a ring 200 points across, from the top to the right.
    private let shape = BiteShape(
        bite: RingBite(item: .derivedData, start: 0, end: 0.25, eaten: 0),
        in: CGRect(x: 0, y: 0, width: 200, height: 200),
        innerRatio: 0.75,
        inset: 2,
        gap: 1.6,
    )

    @Test
    func `the segment fills its share of the ring, clear of the gaps, and nothing else`() {
        let segment = self.shape.segment
        #expect(segment.contains(self.point(0.125, 95)), "near the rim")
        #expect(segment.contains(self.point(0.125, 80)), "near the hole")
        #expect(!segment.contains(self.point(0.3, 90)), "past its end")
        #expect(!segment.contains(self.point(0.125, 70)), "in the hole")
        #expect(!segment.contains(self.point(0.125, 99)), "out by the rim, where the chart rounds it")
        #expect(!segment.contains(CGPoint(x: 100.5, y: 12)), "in the gap at its start")
        #expect(!segment.contains(CGPoint(x: 188, y: 98.5)), "in the gap at its end")
        #expect(segment.contains(CGPoint(x: 104, y: 12)))
        #expect(segment.contains(CGPoint(x: 188, y: 96)))
    }

    /// `share` of the way round the ring from the top, `distance` from its center.
    private func point(_ share: Double, _ distance: Double) -> CGPoint {
        CGPoint(x: 100 + distance * sin(share * 2 * .pi), y: 100 - distance * cos(share * 2 * .pi))
    }
}
