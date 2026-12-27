import SwiftUI

/// What is left of an item's segment of the outer ring while a clean eats
/// it, drawn over the chart, which leaves the segment out meanwhile: bite
/// by bite, each tearing off a chunk and knocking off crumbs, in one Canvas
/// that only redraws while something moves. With Reduce Motion, it fades
/// instead, and nothing is felt or heard. When only parts go, the chart
/// draws the rest of the segment.
struct RingBiteView: View {
    let bite: RingBite
    let color: Color
    /// Less than 1 while another item is selected, as the chart dims it.
    let alpha: Double
    let innerRatio: Double
    let gap: CGFloat
    /// Told of each bite as it goes in.
    private let bites: RingBitesViewModel
    @Environment(\.appearsActive) private var isInFront
    @State private var chews: BiteChews
    @State private var isMoving = false
    /// Room around the ring for the chunks to fly and the crumbs to fall in.
    private let margin = 56.0
    /// Rounded as the chart rounds its segments' corners.
    private let corner = 2.0

    /// - Parameter ringWasThere: whether the ring was on screen before the
    ///   bite; the bites already taken only move if it was.
    init(
        bite: RingBite,
        color: Color,
        alpha: Double,
        innerRatio: Double,
        gap: CGFloat,
        ringWasThere: Bool,
        bites: RingBitesViewModel,
    ) {
        self.bite = bite
        self.color = color
        self.alpha = alpha
        self.innerRatio = innerRatio
        self.gap = gap
        self.bites = bites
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
            // As the frame that shows the bite is drawn, so what is felt can't drift from what is seen.
            .onChange(of: self.chews.done(at: now)) { before, done in
                if done > before {
                    self.bites.wentIn(at: now, isInFront: self.isInFront)
                }
            }
        }
        .padding(-self.margin)
        .onChange(of: self.bite.taken(innerRatio: self.innerRatio), initial: true) { _, taken in
            let now = Date.now.timeIntervalSinceReferenceDate
            let chews = self.chews.taking(taken, at: now)
            self.chews = chews
            // Fewer, when a part couldn't go, moves nothing, and nothing would stop it.
            self.isMoving = chews.isMoving(at: now)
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
        // A part that couldn't go leaves fewer bites than have gone in.
        let done = min(self.chews.done(at: now), shape.count)
        let food = shape.food(after: done)

        // What is left, its fresh cut in shadow, jolting as a chunk tears off.
        if !food.isEmpty {
            var left = context
            let edge = shape.edge(done)
            let jolt = edge.isEmpty ? .zero : self.chews.jolt(at: now, toward: shape.outward(at: edge[edge.count / 2]))
            left.translateBy(x: jolt.width, y: jolt.height)
            self.fill(food, with: flesh, in: &left)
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

        // The chunks, carried off with their cuts in shadow, and the crumbs.
        for bite in self.chews.moving(at: now) {
            let noise = BiteNoise(item: self.bite.item, bite: bite)
            let chunk = shape.chunk(bite)
            let origin = CGPoint(x: chunk.boundingRect.midX, y: chunk.boundingRect.midY)
            if let flight = self.chews.flight(
                of: bite,
                at: now,
                from: origin,
                away: shape.outward(at: origin),
                spin: noise.value(5) * 2 - 1,
            ) {
                self.carry(chunk, of: bite, in: shape, flight: flight, context: context)
            }
            guard let age = self.chews.age(of: bite, at: now) else {
                continue
            }

            let crumbs = BiteCrumbs(
                edge: shape.crumbEdge(bite),
                center: shape.center,
                noise: noise,
                room: CGRect(origin: .zero, size: size),
            )
            for crumb in crumbs.crumbs(at: age) where crumb.opacity > 0 {
                var piece = context
                piece.opacity = crumb.opacity
                let tone = crumb.shade < 0 ? Color.black : Color.white
                piece.fill(
                    Path { $0.addLines(crumb.corners) },
                    with: .color(self.color.mix(with: tone, by: abs(crumb.shade))),
                )
            }
        }
    }

    /// Bite `bite`'s chunk where its flight has got to, its cuts in shadow.
    private func carry(
        _ chunk: Path,
        of bite: Int,
        in shape: BiteShape,
        flight: (transform: CGAffineTransform, opacity: Double),
        context: GraphicsContext,
    ) {
        var carried = context
        carried.opacity = flight.opacity
        carried.concatenate(flight.transform)
        carried.fill(chunk, with: .color(self.color))
        carried.clip(to: chunk)
        for cut in [shape.edge(bite - 1), shape.edge(bite)] where !cut.isEmpty {
            carried.stroke(
                Path { $0.addLines(cut) },
                with: .color(self.color.mix(with: .black, by: 0.3)),
                style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round),
            )
        }
    }

    private func shape(in rect: CGRect) -> BiteShape {
        BiteShape(
            bite: self.bite,
            in: rect,
            innerRatio: self.innerRatio,
            inset: self.corner,
            gap: self.gap,
            // Dimmed, the two would show through each other where they overlap.
            joinsRest: self.alpha == 1,
        )
    }

    /// Filled, then drawn over with a line twice the corner wide, it has the
    /// chart's rounded corners.
    private func fill(_ path: Path, with shading: GraphicsContext.Shading, in context: inout GraphicsContext) {
        context.fill(path, with: shading)
        context.stroke(path, with: shading, style: StrokeStyle(lineWidth: 2 * self.corner, lineJoin: .round))
    }
}
