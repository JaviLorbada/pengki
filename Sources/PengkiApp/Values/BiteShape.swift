import SwiftUI

/// An item's segment of the ring and the bites a clean takes out of it, in
/// points: what is left after each bite, the chunk each one tears off and
/// the edge it leaves, drawn as the chart draws its segments, inside the
/// gaps between them with rounded corners. The bites eat it clockwise from
/// its start, each right across the ring with three tooth marks
/// (`BiteProfile`) and a little different from the last (`BiteNoise`); the
/// last takes all that is left. When the clean takes only the start of a
/// segment, the last leaves a rim with its tooth marks on the rest, which
/// the chart draws.
struct BiteShape {
    /// The bites the whole segment takes.
    let count: Int
    let center: CGPoint
    private let outer: Double
    private let inner: Double
    private let to: Double
    /// Where the item's whole segment ends, with the rest that stays.
    private let itemTo: Double
    /// From the edge of a segment to where its shape is drawn: half the gap and the corners.
    private let clearance: Double
    /// How far past its end the shape reaches over the rest; nil when it stays clear of it.
    private let overlap: Double?
    /// Each bite's cut edge, from the hole to the rim, as angles clockwise
    /// from the top and distances from the center; first the segment's start.
    private let fronts: [[(angle: Double, distance: Double)]]
    /// Points on a bite's edge across the ring.
    private let steps = 48

    /// The segment of `bite` in a ring filling `rect`, whose hole is
    /// `innerRatio` of it across and whose segments stand `gap` apart,
    /// `inset` inside its edges as the chart rounds its corners: fill it,
    /// then stroke it twice `inset` wide. `joinsRest` covers the gap to the
    /// rest of a segment that goes only in part, so the two look like one.
    init(bite: RingBite, in rect: CGRect, innerRatio: Double, inset: Double, gap: Double, joinsRest: Bool = false) {
        let radius = min(rect.width, rect.height) / 2
        let thickness = radius * (1 - innerRatio)
        let outer = radius - inset
        let inner = radius * innerRatio + inset
        let clearance = gap / 2 + inset
        let from = bite.start * 2 * .pi
        let to = bite.end * 2 * .pi
        let count = bite.count(innerRatio: innerRatio)
        self.count = count
        self.center = CGPoint(x: rect.midX, y: rect.midY)
        self.outer = outer
        self.inner = inner
        self.to = to
        self.itemTo = bite.itemEnd * 2 * .pi
        self.clearance = clearance
        // Past the rest's own gap and rounded corners.
        self.overlap = bite.isPart && joinsRest ? gap / 2 + 2 * inset : nil

        let first = from + asin(min(1, clearance / outer))
        let last = to - asin(min(1, clearance / outer))
        // The rim the bites go along, in the ring's thickness.
        let length = max(0, last - first) * radius / thickness
        let profile = BiteProfile()
        // The last of a part's bites stops where its deepest tooth reaches the rest.
        let eaten = bite.isPart ? max(length * 0.6, length - 0.35) : length
        let steps = self.steps
        var fronts = [[
            (angle: from + asin(min(1, clearance / inner)), distance: inner),
            (angle: first, distance: outer),
        ]]
        for index in 1..<(bite.isPart ? count + 1 : count) {
            let noise = BiteNoise(item: bite.item, bite: index)
            let teeth = 0.85 + 0.35 * noise.value(0)
            let arch = 0.8 + 0.4 * noise.value(1)
            let tilt = (noise.value(3) - 0.5) * 0.3
            // How far along the rim from the start the bite's middle reaches.
            let reach = Double(index) * eaten / Double(count) + (noise.value(2) - 0.5) * 0.25
            fronts.append((0...steps).map { step in
                let across = Double(step) / Double(steps)
                let distance = inner + (outer - inner) * across
                let ahead = reach + profile.reach(across: across, teeth: teeth, arch: arch) + tilt * (across - 0.5)
                let margin = asin(min(1, clearance / distance))
                let angle = first + ahead * thickness / radius
                // The start last: a part can be narrower than the gaps at its two ends.
                return (angle: max(from + margin, min(to - margin, angle)), distance: distance)
            })
        }
        self.fronts = fronts
    }

    /// What is left after `bites` of them: the whole segment before the
    /// first, and nothing after the last, unless the rest stays.
    func food(after bites: Int) -> Path {
        guard bites >= 0, bites < self.fronts.count else {
            return Path()
        }

        let front = self.fronts[bites]
        var path = Path()
        self.trace(front.map(self.point), into: &path)
        self.arc(at: self.outer, from: front[front.count - 1].angle, to: self.end(at: self.outer), into: &path)
        self.arc(at: self.inner, from: self.end(at: self.inner), to: front[0].angle, into: &path)
        path.closeSubpath()
        return path
    }

    /// What bite `bite`, counted from 1, tears off: what was left before it
    /// up to the edge it leaves, and for the last, all of it.
    func chunk(_ bite: Int) -> Path {
        guard bite >= 1, bite <= self.count else {
            return Path()
        }
        guard bite < self.fronts.count else {
            return self.food(after: bite - 1)
        }

        let front = self.fronts[bite]
        let before = self.fronts[bite - 1]
        var path = Path()
        self.trace(front.map(self.point), into: &path)
        self.arc(at: self.outer, from: front[front.count - 1].angle, to: before[before.count - 1].angle, into: &path)
        self.trace(before.reversed().map(self.point), into: &path)
        self.arc(at: self.inner, from: before[0].angle, to: front[0].angle, into: &path)
        path.closeSubpath()
        return path
    }

    /// Where bite `bite`'s crumbs break off: the edge it leaves, or for the
    /// last, the edge it bites into.
    func crumbEdge(_ bite: Int) -> [CGPoint] {
        guard bite >= 1, bite <= self.count else {
            return []
        }

        return self.fronts[min(bite, self.fronts.count - 1)].map(self.point)
    }

    /// Straight out from the ring's center through `point`.
    func outward(at point: CGPoint) -> CGVector {
        let length = max(0.001, hypot(point.x - self.center.x, point.y - self.center.y))
        return CGVector(dx: (point.x - self.center.x) / length, dy: (point.y - self.center.y) / length)
    }

    /// The edge bite `bite` leaves on what is left, from the hole to the
    /// rim; none for the last when it leaves nothing.
    func edge(_ bite: Int) -> [CGPoint] {
        guard bite >= 1, bite < self.fronts.count else {
            return []
        }

        return self.fronts[bite].map(self.point)
    }

    /// Where the shape ends at `distance` from the center: clear of the gap,
    /// or over the rest, never into the next item however little stays.
    private func end(at distance: Double) -> Double {
        let margin = asin(min(1, self.clearance / distance))
        guard let overlap else {
            return self.to - margin
        }

        return min(self.to + asin(min(1, overlap / distance)), self.itemTo - margin)
    }

    private func point(_ polar: (angle: Double, distance: Double)) -> CGPoint {
        CGPoint(
            x: self.center.x + polar.distance * sin(polar.angle),
            y: self.center.y - polar.distance * cos(polar.angle),
        )
    }

    /// `points` on from where `path` has got to, or starting it.
    private func trace(_ points: [CGPoint], into path: inout Path) {
        for point in points {
            if path.isEmpty {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
    }

    /// The rim at `distance` from angle `start` to `finish`, either way
    /// round, a point for about every point of it.
    private func arc(at distance: Double, from start: Double, to finish: Double, into path: inout Path) {
        let steps = max(1, Int(abs(finish - start) * distance))
        self.trace((0...steps).map { step in
            self.point((angle: start + (finish - start) * Double(step) / Double(steps), distance: distance))
        }, into: &path)
    }
}
