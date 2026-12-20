import SwiftUI

/// An item's segment of the ring while a clean eats it, in points, drawn
/// as the chart draws its segments: inside the gaps between them, with
/// rounded corners.
struct BiteShape {
    let center: CGPoint
    private let outer: Double
    private let inner: Double
    private let from: Double
    private let to: Double
    private let clearance: Double

    /// The segment of `bite` in a ring filling `rect`, whose hole is
    /// `innerRatio` of it across and whose segments stand `gap` apart,
    /// `inset` inside its edges as the chart rounds its corners: fill it,
    /// then stroke it twice `inset` wide.
    init(bite: RingBite, in rect: CGRect, innerRatio: Double, inset: Double, gap: Double) {
        let radius = min(rect.width, rect.height) / 2
        self.center = CGPoint(x: rect.midX, y: rect.midY)
        self.outer = radius - inset
        self.inner = radius * innerRatio + inset
        self.from = bite.start * 2 * .pi
        self.to = bite.end * 2 * .pi
        self.clearance = gap / 2 + inset
    }

    /// The whole segment.
    var segment: Path {
        // Angles from the top, clockwise; Path's start at the right.
        let turn = Double.pi / 2
        var path = Path()
        path.addArc(
            center: self.center,
            radius: self.outer,
            startAngle: .radians(self.start(at: self.outer) - turn),
            endAngle: .radians(self.end(at: self.outer) - turn),
            clockwise: false,
        )
        path.addArc(
            center: self.center,
            radius: self.inner,
            startAngle: .radians(self.end(at: self.inner) - turn),
            endAngle: .radians(self.start(at: self.inner) - turn),
            clockwise: true,
        )
        path.closeSubpath()
        return path
    }

    /// Where the segment starts at `distance` from the center, clear of the gap.
    private func start(at distance: Double) -> Double {
        self.from + asin(min(1, self.clearance / distance))
    }

    /// Where the segment ends at `distance` from the center, clear of the gap.
    private func end(at distance: Double) -> Double {
        self.to - asin(min(1, self.clearance / distance))
    }
}
