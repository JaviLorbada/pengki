import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

@Suite("Bite crumbs")
struct BiteCrumbsTests {
    /// A cut across the ring's right side, 100 points from its center.
    private let crumbs = BiteCrumbs(
        edge: [CGPoint(x: 175, y: 100), CGPoint(x: 200, y: 100)],
        center: CGPoint(x: 100, y: 100),
        noise: BiteNoise(item: .derivedData, bite: 3),
    )

    @Test
    func `crumbs break off along the cut`() {
        let start = self.crumbs.crumbs(at: 0)
        #expect(start.count > 5)
        #expect(start.allSatisfy { $0.center.x >= 175 && $0.center.x <= 200 && $0.center.y == 100 })
        #expect(start.allSatisfy { $0.opacity == 1 })
    }

    @Test
    func `they fly away from the ring and fall`() {
        let start = self.crumbs.crumbs(at: 0)
        #expect(
            zip(start, self.crumbs.crumbs(at: 0.4)).allSatisfy { $1.center.x > $0.center.x },
            "away from its center",
        )
        let middle = self.crumbs.crumbs(at: 0.3)
        #expect(zip(middle, self.crumbs.crumbs(at: 0.6)).allSatisfy { $1.center.y > $0.center.y }, "down")
    }

    @Test
    func `they fade and are gone within a second`() {
        #expect(self.crumbs.crumbs(at: 0.5).contains { $0.opacity < 1 })
        #expect(self.crumbs.crumbs(at: self.crumbs.lifetime).allSatisfy { $0.opacity == 0 })
        #expect(self.crumbs.lifetime < 1)
    }

    @Test
    func `the same crumbs each time, and different ones for another bite`() {
        let again = BiteCrumbs(
            edge: [CGPoint(x: 175, y: 100), CGPoint(x: 200, y: 100)],
            center: CGPoint(x: 100, y: 100),
            noise: BiteNoise(item: .derivedData, bite: 3),
        )
        let other = BiteCrumbs(
            edge: [CGPoint(x: 175, y: 100), CGPoint(x: 200, y: 100)],
            center: CGPoint(x: 100, y: 100),
            noise: BiteNoise(item: .derivedData, bite: 4),
        )
        #expect(again.crumbs(at: 0.3).map(\.center) == self.crumbs.crumbs(at: 0.3).map(\.center))
        #expect(other.crumbs(at: 0.3).map(\.center) != self.crumbs.crumbs(at: 0.3).map(\.center))
    }
}
