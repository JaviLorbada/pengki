import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

@Suite("Bite crumbs")
struct BiteCrumbsTests {
    /// The Canvas they are drawn in: a ring 200 points across, and 56 points all round it.
    private let room = CGRect(x: -56, y: -56, width: 312, height: 312)
    /// A cut across the ring's right side, 100 points from its center.
    private var crumbs: BiteCrumbs {
        BiteCrumbs(
            edge: [CGPoint(x: 175, y: 100), CGPoint(x: 200, y: 100)],
            center: CGPoint(x: 100, y: 100),
            noise: BiteNoise(item: .derivedData, bite: 3),
            room: self.room,
        )
    }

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
    func `they have faded before they reach the edge of what they are drawn in`() {
        let cuts = [
            [CGPoint(x: 100, y: 175), CGPoint(x: 100, y: 200)],
            [CGPoint(x: 175, y: 100), CGPoint(x: 200, y: 100)],
            [CGPoint(x: 100, y: 25), CGPoint(x: 100, y: 0)],
        ]
        for cut in cuts {
            for bite in 1...20 {
                let crumbs = BiteCrumbs(
                    edge: cut,
                    center: CGPoint(x: 100, y: 100),
                    noise: BiteNoise(item: .derivedData, bite: bite),
                    room: self.room,
                )
                for frame in 0...Int(crumbs.lifetime * 120) {
                    let shown = crumbs.crumbs(at: Double(frame) / 120).filter { $0.opacity > 0 }
                    let inside = shown.allSatisfy { $0.corners.allSatisfy(self.room.contains) }
                    #expect(inside, "bite \(bite), frame \(frame)")
                }
            }
        }
    }

    @Test
    func `the same crumbs each time, and different ones for another bite`() {
        let again = BiteCrumbs(
            edge: [CGPoint(x: 175, y: 100), CGPoint(x: 200, y: 100)],
            center: CGPoint(x: 100, y: 100),
            noise: BiteNoise(item: .derivedData, bite: 3),
            room: self.room,
        )
        let other = BiteCrumbs(
            edge: [CGPoint(x: 175, y: 100), CGPoint(x: 200, y: 100)],
            center: CGPoint(x: 100, y: 100),
            noise: BiteNoise(item: .derivedData, bite: 4),
            room: self.room,
        )
        #expect(again.crumbs(at: 0.3).map(\.center) == self.crumbs.crumbs(at: 0.3).map(\.center))
        #expect(other.crumbs(at: 0.3).map(\.center) != self.crumbs.crumbs(at: 0.3).map(\.center))
    }
}
