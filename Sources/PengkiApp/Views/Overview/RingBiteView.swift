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
    /// How large a bite is drawn, next to the overview's: all of it is laid
    /// out as there and drawn this many times as large, the chunks, the
    /// crumbs and how far they fly.
    let scale: Double
    let margin: Double
    /// Told of each bite as it goes in.
    private let bites: RingBitesViewModel
    /// Whether the ring was on screen before the bite.
    private let ringWasThere: Bool
    /// Once it has shown, bites or fade, so the bites don't start over when
    /// Reduce Motion is switched off.
    @State private var hasShown = false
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
        scale: Double,
        margin: Double,
        ringWasThere: Bool,
        bites: RingBitesViewModel,
    ) {
        self.bite = bite
        self.color = color
        self.alpha = alpha
        self.innerRatio = innerRatio
        self.gap = gap
        self.scale = scale
        self.margin = margin
        self.bites = bites
        self.ringWasThere = ringWasThere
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
        .onAppear {
            self.hasShown = true
        }
    }

    private var fading: some View {
        Canvas { context, size in
            context.scaleBy(x: self.scale, y: self.scale)
            let shape = self.shape(in: self.unscaled(CGRect(origin: .zero, size: size)))
            self.fill(shape.food(after: 0), with: .color(self.color), in: &context)
        }
        .opacity(self.bite.opacity)
    }

    private var biting: some View {
        ChewingView(
            taken: self.bite.taken(innerRatio: self.innerRatio),
            chews: BiteChews(
                self.bite,
                innerRatio: self.innerRatio,
                ringWasThere: self.ringWasThere && !self.hasShown,
            ),
            margin: self.margin,
            bites: self.bites,
            draw: self.draw,
        )
    }

    /// Draws a moment of the bites in `ring`, with `room` around it.
    func draw(
        _ chews: BiteChews,
        at now: TimeInterval,
        in context: inout GraphicsContext,
        ring: CGRect,
        room: CGRect,
    ) {
        context.scaleBy(x: self.scale, y: self.scale)
        let shape = self.shape(in: self.unscaled(ring))
        let flesh = GraphicsContext.Shading.color(self.color)
        // A part that couldn't go leaves fewer bites than have gone in.
        let done = min(chews.done(at: now), shape.count)
        let food = shape.food(after: done)

        // What is left, its fresh cut in shadow, jolting as a chunk tears off.
        if !food.isEmpty {
            var left = context
            let edge = shape.edge(done)
            let jolt = edge.isEmpty ? .zero : chews.jolt(at: now, toward: shape.outward(at: edge[edge.count / 2]))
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
        for bite in chews.moving(at: now) {
            let noise = BiteNoise(item: self.bite.item, bite: bite)
            let chunk = shape.chunk(bite)
            let origin = CGPoint(x: chunk.boundingRect.midX, y: chunk.boundingRect.midY)
            if let flight = chews.flight(
                of: bite,
                at: now,
                from: origin,
                away: shape.outward(at: origin),
                spin: noise.value(5) * 2 - 1,
            ) {
                let fullness = chews.fullness(of: bite, at: now)
                let cuts = [shape.edge(bite - 1), shape.edge(bite)]
                self.carry(chunk, cuts: cuts, flight: flight, fullness: fullness, context: context)
            }
            guard let age = chews.age(of: bite, at: now) else {
                continue
            }

            let crumbs = BiteCrumbs(
                edge: shape.crumbEdge(bite),
                center: shape.center,
                noise: noise,
                room: self.unscaled(room),
            )
            crumbs.draw(at: age, color: self.color, in: context)
        }
    }

    /// A bite's chunk where its flight has got to, its cuts in shadow.
    /// With a `fullness` of 1 it is as wide as the ring it was part of, and
    /// its cuts don't show yet.
    private func carry(
        _ chunk: Path,
        cuts: [[CGPoint]],
        flight: (transform: CGAffineTransform, opacity: Double),
        fullness: Double,
        context: GraphicsContext,
    ) {
        var carried = context
        carried.opacity = flight.opacity
        carried.concatenate(flight.transform)
        self.fill(chunk, with: .color(self.color), fullness: fullness, in: &carried)
        carried.clip(to: chunk)
        carried.opacity *= 1 - fullness
        for cut in cuts where !cut.isEmpty {
            carried.stroke(
                Path { $0.addLines(cut) },
                with: .color(self.color.mix(with: .black, by: 0.3)),
                style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round),
            )
        }
    }

    private func unscaled(_ rect: CGRect) -> CGRect {
        rect.applying(CGAffineTransform(scaleX: 1 / self.scale, y: 1 / self.scale))
    }

    private func shape(in rect: CGRect) -> BiteShape {
        BiteShape(
            bite: self.bite,
            in: rect,
            innerRatio: self.innerRatio,
            inset: self.corner / self.scale,
            gap: self.gap / self.scale,
            // Dimmed, the two would show through each other where they overlap.
            joinsRest: self.alpha == 1,
        )
    }

    /// Filled, then drawn over with a line twice the corner wide, it has the
    /// chart's rounded corners. The line is thinner with less `fullness`.
    private func fill(
        _ path: Path,
        with shading: GraphicsContext.Shading,
        fullness: Double = 1,
        in context: inout GraphicsContext,
    ) {
        context.fill(path, with: shading)
        guard fullness > 0 else {
            return
        }

        context.stroke(
            path,
            with: shading,
            style: StrokeStyle(lineWidth: 2 * self.corner / self.scale * fullness, lineJoin: .round),
        )
    }
}
