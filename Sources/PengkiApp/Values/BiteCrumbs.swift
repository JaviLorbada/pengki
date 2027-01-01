import SwiftUI

/// The crumbs a bite knocks off the ring: they break off along the edge it
/// cuts, fly away from the ring, fall and fade, sooner if they near the
/// edge of the Canvas they are drawn in, which would cut them off. None of
/// them is a view.
struct BiteCrumbs {
    /// A crumb at a moment of its fall.
    struct Crumb {
        let center: CGPoint
        /// Its uneven corners, around its center, as it turns.
        let corners: [CGPoint]
        let opacity: Double
        /// Darker than its segment below 0, lighter above.
        let shade: Double
    }

    private let edge: [CGPoint]
    private let center: CGPoint
    private let noise: BiteNoise
    private let room: CGRect
    private let count = 14
    /// Points a second each second, down.
    private let gravity = 330.0
    /// The longest a crumb lasts, in seconds.
    let lifetime = 0.85
    /// How near the edge of its room a crumb starts to fade, in points.
    private let nearing = 20.0

    /// The crumbs off `edge`, the cut, in a ring around `center`, drawn in `room`.
    init(edge: [CGPoint], center: CGPoint, noise: BiteNoise, room: CGRect) {
        self.edge = edge
        self.center = center
        self.noise = noise
        self.room = room
    }

    /// Where each crumb is `age` seconds after the bite.
    func crumbs(at age: Double) -> [Crumb] {
        guard self.edge.count > 1 else {
            return []
        }

        return (0..<self.count).map { index in
            let random = { (property: Int) in self.noise.value(100 + index * 20 + property) }
            let start = self.point(along: random(0))
            let away = self.away(from: start)
            let speed = 30 + 60 * random(1)
            let sideways = (random(2) - 0.5) * 50
            let velocity = CGVector(
                dx: away.dx * speed - away.dy * sideways,
                dy: away.dy * speed + away.dx * sideways - (25 + 45 * random(3)),
            )
            let center = CGPoint(
                x: start.x + velocity.dx * age,
                y: start.y + velocity.dy * age + self.gravity * age * age / 2,
            )
            let life = self.lifetime * (0.6 + 0.4 * random(4))
            let size = 1.3 + 2.6 * random(5) * random(5)
            // How far its corners are from the edge of its room, at the least.
            let clearance = min(
                center.x - self.room.minX,
                self.room.maxX - center.x,
                center.y - self.room.minY,
                self.room.maxY - center.y,
            ) - size * 1.2
            let angle = random(6) * 2 * .pi + (random(7) - 0.5) * 18 * age
            let corners = (0..<4).map { corner in
                let reach = size * (0.65 + 0.55 * random(10 + corner))
                let turn = angle + Double(corner) * .pi / 2
                return CGPoint(x: center.x + reach * cos(turn), y: center.y + reach * sin(turn))
            }
            return Crumb(
                center: center,
                corners: corners,
                opacity: min(1, max(0, min((life - age) / (life * 0.4), clearance / self.nearing))),
                shade: random(9) * 0.45 - 0.25,
            )
        }
    }

    /// Draws them `age` seconds after the bite, in shades of `color`.
    func draw(at age: Double, color: Color, in context: GraphicsContext) {
        // Looked up once: each crumb doing so took most of the time a bite takes to draw.
        let color = Color(color.resolve(in: context.environment))
        for crumb in self.crumbs(at: age) where crumb.opacity > 0 {
            var piece = context
            piece.opacity = crumb.opacity
            let tone = crumb.shade < 0 ? Color.black : Color.white
            piece.fill(
                Path { $0.addLines(crumb.corners) },
                with: .color(color.mix(with: tone, by: abs(crumb.shade))),
            )
        }
    }

    /// The point `fraction` of the way along the edge.
    private func point(along fraction: Double) -> CGPoint {
        let lengths = zip(self.edge, self.edge.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }
        var left = fraction * lengths.reduce(0, +)
        for (index, length) in lengths.enumerated() {
            if left <= length, length > 0 {
                let from = self.edge[index]
                let to = self.edge[index + 1]
                return CGPoint(x: from.x + (to.x - from.x) * left / length, y: from.y + (to.y - from.y) * left / length)
            }
            left -= length
        }
        return self.edge[self.edge.count - 1]
    }

    /// Straight out from the ring's center through `point`.
    private func away(from point: CGPoint) -> CGVector {
        let length = max(0.001, hypot(point.x - self.center.x, point.y - self.center.y))
        return CGVector(dx: (point.x - self.center.x) / length, dy: (point.y - self.center.y) / length)
    }
}
