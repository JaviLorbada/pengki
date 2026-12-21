import SwiftUI

/// What is left of an item's segment of the outer ring while a clean eats
/// it, drawn over the chart, which leaves the segment out meanwhile: bite
/// by bite, each tearing off a chunk, in one Canvas that only redraws while
/// something moves. With Reduce Motion, it fades instead.
struct RingBiteView: View {
    let bite: RingBite
    let color: Color
    /// Less than 1 while another item is selected, as the chart dims it.
    let alpha: Double
    let innerRatio: Double
    let gap: CGFloat
    @State private var chews: BiteChews
    @State private var isMoving = false
    /// Room around the ring for the chunks to fly in.
    private let margin = 24.0
    /// Rounded as the chart rounds its segments' corners.
    private let corner = 2.0

    /// - Parameter ringWasThere: whether the ring was on screen before the
    ///   bite; the bites already taken only move if it was.
    init(bite: RingBite, color: Color, alpha: Double, innerRatio: Double, gap: CGFloat, ringWasThere: Bool) {
        self.bite = bite
        self.color = color
        self.alpha = alpha
        self.innerRatio = innerRatio
        self.gap = gap
        self._chews = State(initialValue: BiteChews(bite, innerRatio: innerRatio, ringWasThere: ringWasThere))
    }

    var body: some View {
        Group {
            if Motion.reduced {
                self.fading
            } else {
                self.biting
            }
        }
        .opacity(self.alpha)
    }

    private var fading: some View {
        Canvas { context, size in
            let shape = self.shape(in: CGRect(origin: .zero, size: size))
            self.fill(shape.food(after: 0), with: .color(self.color), in: &context)
        }
        .opacity(self.bite.opacity)
    }

    private var biting: some View {
        TimelineView(.animation(paused: !self.isMoving)) { timeline in
            let now = self.chews.drawing(at: timeline.date.timeIntervalSinceReferenceDate, isMoving: self.isMoving)
            Canvas { context, size in
                self.draw(at: now, in: &context, size: size)
            }
        }
        .padding(-self.margin)
        .onChange(of: self.bite.taken(innerRatio: self.innerRatio), initial: true) { _, taken in
            self.chews = self.chews.taking(taken, at: Date.now.timeIntervalSinceReferenceDate)
            self.isMoving = true
        }
        .task(id: self.chews.settled) {
            try? await Task.sleep(for: .seconds(max(0, self.chews.settled - Date.now.timeIntervalSinceReferenceDate)))
            if !Task.isCancelled, self.chews.settled <= Date.now.timeIntervalSinceReferenceDate {
                self.isMoving = false
            }
        }
    }

    private func draw(at now: TimeInterval, in context: inout GraphicsContext, size: CGSize) {
        let ring = CGRect(x: 0, y: 0, width: size.width, height: size.height).insetBy(dx: self.margin, dy: self.margin)
        let shape = self.shape(in: ring)
        let flesh = GraphicsContext.Shading.color(self.color)
        let done = self.chews.done(at: now)

        // What is left, its fresh cut in shadow.
        if done < shape.count {
            var left = context
            self.fill(shape.food(after: done), with: flesh, in: &left)
            let edge = shape.edge(done)
            if !edge.isEmpty {
                left.blendMode = .sourceAtop
                for (width, shadow) in [(7.0, 0.12), (2.5, 0.3)] {
                    left.stroke(
                        Path { $0.addLines(edge) },
                        with: .color(self.color.mix(with: .black, by: shadow)),
                        style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round),
                    )
                }
            }
        }

        // The chunks, carried off with their cuts in shadow.
        for bite in self.chews.moving(at: now) {
            let chunk = shape.chunk(bite)
            let origin = CGPoint(x: chunk.boundingRect.midX, y: chunk.boundingRect.midY)
            guard let flight = self.chews.flight(
                of: bite,
                at: now,
                from: origin,
                away: shape.outward(at: origin),
                spin: BiteNoise(item: self.bite.item, bite: bite).value(5) * 2 - 1,
            ) else {
                continue
            }

            var carried = context
            carried.opacity = flight.opacity
            carried.concatenate(flight.transform)
            carried.fill(chunk, with: flesh)
            carried.clip(to: chunk)
            for cut in [shape.edge(bite - 1), shape.edge(bite)] where !cut.isEmpty {
                carried.stroke(
                    Path { $0.addLines(cut) },
                    with: .color(self.color.mix(with: .black, by: 0.3)),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round),
                )
            }
        }
    }

    private func shape(in rect: CGRect) -> BiteShape {
        BiteShape(bite: self.bite, in: rect, innerRatio: self.innerRatio, inset: self.corner, gap: self.gap)
    }

    /// Filled, then drawn over with a line twice the corner wide, it has the
    /// chart's rounded corners.
    private func fill(_ path: Path, with shading: GraphicsContext.Shading, in context: inout GraphicsContext) {
        context.fill(path, with: shading)
        context.stroke(path, with: shading, style: StrokeStyle(lineWidth: 2 * self.corner, lineJoin: .round))
    }
}
