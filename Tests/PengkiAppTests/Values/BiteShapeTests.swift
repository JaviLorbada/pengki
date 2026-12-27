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
    func `before the first bite, what is left is the whole segment, clear of the gaps`() {
        let whole = self.shape.food(after: 0)
        #expect(whole.contains(self.point(0.125, 95)), "near the rim")
        #expect(whole.contains(self.point(0.125, 80)), "near the hole")
        #expect(!whole.contains(self.point(0.3, 90)), "past its end")
        #expect(!whole.contains(self.point(0.125, 70)), "in the hole")
        #expect(!whole.contains(self.point(0.125, 99)), "out by the rim, where the chart rounds it")
        #expect(!whole.contains(CGPoint(x: 100.5, y: 12)), "in the gap at its start")
        #expect(!whole.contains(CGPoint(x: 188, y: 98.5)), "in the gap at its end")
        #expect(whole.contains(CGPoint(x: 104, y: 12)))
        #expect(whole.contains(CGPoint(x: 188, y: 96)))
    }

    @Test
    func `the bites eat the segment from its start until nothing is left`() {
        let areas = (0...self.shape.count).map { self.area(self.shape.food(after: $0)) }
        #expect(zip(areas, areas.dropFirst()).allSatisfy { $0 > $1 })
        #expect(areas.last == 0)
        let half = self.shape.food(after: self.shape.count / 2)
        #expect(!half.contains(self.point(0.02, 88)), "its start eaten")
        #expect(half.contains(self.point(0.23, 88)), "its end not yet")
    }

    @Test
    func `each bite cuts through the ring and leaves tooth marks`() {
        let edge = self.shape.edge(2)
        #expect(abs(self.distance(edge[0]) - 77) < 0.5, "from the hole")
        #expect(abs(self.distance(edge[edge.count - 1]) - 98) < 0.5, "to the rim")
        // Three tooth marks: across the ring, the edge goes forward and back three times.
        let steps = zip(edge, edge.dropFirst()).map { self.angle($1) - self.angle($0) }.filter { $0 != 0 }
        let turns = zip(steps, steps.dropFirst()).filter { $0 * $1 < 0 }
        #expect(turns.count >= 5)
    }

    @Test
    func `a chunk is what its bite takes of what was left`() {
        for bite in 1...self.shape.count {
            let taken = self.area(self.shape.food(after: bite - 1)) - self.area(self.shape.food(after: bite))
            #expect(abs(self.area(self.shape.chunk(bite)) - taken) < taken * 0.05 + 1)
        }
    }

    @Test
    func `the last bite of a part leaves its tooth marks on the rest`() {
        let part = BiteShape(
            bite: RingBite(item: .derivedData, start: 0, end: 0.125, itemEnd: 0.25, eaten: 2),
            in: CGRect(x: 0, y: 0, width: 200, height: 200),
            innerRatio: 0.75,
            inset: 2,
            gap: 1.6,
            joinsRest: true,
        )
        let rim = part.food(after: part.count)
        #expect(!rim.contains(self.point(0.06, 88)), "eaten")
        #expect(rim.contains(self.point(0.128, 88)), "over the gap to the rest")
        #expect(!rim.contains(self.point(0.15, 88)), "the chart draws the rest")
        #expect(!part.edge(part.count).isEmpty)
        #expect(self.area(part.chunk(part.count)) > 0)
        #expect(part.food(after: part.count + 1).isEmpty)
    }

    @Test
    func `the tooth marks stay inside the item, however little of it stays`() {
        let part = CleanShare(before: 1000, taking: 999).portion(of: 0.025)
        let shape = BiteShape(
            bite: RingBite(item: .derivedData, start: 0, end: part, itemEnd: 0.025, eaten: 0),
            in: CGRect(x: 0, y: 0, width: 240, height: 240),
            innerRatio: 0.75,
            inset: 2,
            gap: 1.6,
            joinsRest: true,
        )
        var past: [CGPoint] = []
        for distance in stride(from: 90.0, through: 120, by: 1) {
            for share in stride(from: 0.025, through: 0.05, by: 0.0005) {
                let angle = share * 2 * .pi
                past.append(CGPoint(x: 120 + distance * sin(angle), y: 120 - distance * cos(angle)))
            }
        }
        for bites in 0...shape.count {
            // As it is drawn: filled, and stroked twice the inset wide.
            let food = shape.food(after: bites)
            let drawn = food.union(food.strokedPath(StrokeStyle(lineWidth: 4, lineJoin: .round)))
            #expect(past.count { drawn.contains($0) } == 0, "after \(bites) bites")
        }
    }

    @Test
    func `a bite of a part too narrow for tooth marks never goes back past its start`() {
        // 5 points at the rim, where the gaps and corners take 5.6.
        let part = BiteShape(
            bite: RingBite(item: .derivedData, start: 0, end: 5 / (200 * .pi), itemEnd: 0.1, eaten: 2),
            in: CGRect(x: 0, y: 0, width: 200, height: 200),
            innerRatio: 0.75,
            inset: 2,
            gap: 1.6,
        )
        #expect(part.count == 1)
        #expect(part.edge(1).allSatisfy { self.angle($0) >= asin(2.8 / self.distance($0)) - 0.0001 })
    }

    @Test
    func `chunks fly away from the ring`() {
        let away = self.shape.outward(at: self.point(0.25, 90))
        #expect(abs(away.dx - 1) < 0.001)
        #expect(abs(away.dy) < 0.001)
    }

    @Test
    func `every bite is a little different, and the same each time`() {
        let again = BiteShape(
            bite: RingBite(item: .derivedData, start: 0, end: 0.25, eaten: 1),
            in: CGRect(x: 0, y: 0, width: 200, height: 200),
            innerRatio: 0.75,
            inset: 2,
            gap: 1.6,
        )
        #expect(again.edge(1) == self.shape.edge(1))
        // Each edge's angles from its own middle.
        let shapes = [1, 2].map { bite in
            let angles = self.shape.edge(bite).map(self.angle)
            return angles.map { (($0 - angles[angles.count / 2]) * 1000).rounded() }
        }
        #expect(shapes[0] != shapes[1])
    }

    /// `share` of the way round the ring from the top, `distance` from its center.
    private func point(_ share: Double, _ distance: Double) -> CGPoint {
        CGPoint(x: 100 + distance * sin(share * 2 * .pi), y: 100 - distance * cos(share * 2 * .pi))
    }

    private func distance(_ point: CGPoint) -> Double {
        hypot(point.x - 100, point.y - 100)
    }

    /// Clockwise from the top.
    private func angle(_ point: CGPoint) -> Double {
        atan2(point.x - 100, 100 - point.y)
    }

    /// The area a path of straight lines encloses.
    private func area(_ path: Path) -> Double {
        var points: [CGPoint] = []
        let collect: (Path.Element) -> Void = { element in
            switch element {
            case let .move(to: point),
                 let .line(to: point):
                points.append(point)
            default:
                break
            }
        }
        path.forEach(collect)
        guard points.count > 2 else {
            return 0
        }

        let twice = zip(points, points.dropFirst() + [points[0]]).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y }
        return abs(twice) / 2
    }
}
