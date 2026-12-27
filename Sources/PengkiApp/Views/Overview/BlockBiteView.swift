import SwiftUI

/// An item's block while a clean eats it, in place of the block itself:
/// mouthful by mouthful from its corner, each tearing off a chunk and
/// knocking off crumbs as the ring's bites do. With Reduce Motion, what
/// goes fades instead, and nothing is felt or heard.
struct BlockBiteView: View {
    let bite: BlockBite
    let fill: Color
    let edge: Color
    let edgeWidth: CGFloat
    /// The bites already in as it came on screen.
    let chews: BiteChews
    /// Told of each bite as it goes in.
    let bites: RingBitesViewModel
    /// Once it has shown, bites or fade, so the bites don't start over at
    /// another size, or when Reduce Motion is switched off.
    @State private var hasShown = false
    /// Where the chunks fly and what is left jolts: out of the bitten corner.
    private let away = CGVector(dx: -0.65, dy: -0.76)

    var body: some View {
        Group {
            if Motion.reduced {
                self.fading
            } else {
                self.biting
            }
        }
        .onAppear {
            self.hasShown = true
        }
    }

    /// The bites that fit depend on the block's size. At a new one, those the
    /// clean has got to are in already: none goes in, or is felt, twice.
    private var biting: some View {
        GeometryReader { proxy in
            let taken = self.bite.taken(of: self.shape(in: proxy.frame(in: .local)).count)
            ChewingView(
                taken: taken,
                chews: self.hasShown ? BiteChews(alreadyIn: taken) : self.chews,
                bites: self.bites,
                draw: self.draw,
            )
            .id([proxy.size.width, proxy.size.height])
            .transition(.identity)
        }
    }

    private var fading: some View {
        ZStack {
            Canvas { context, size in
                let shape = self.shape(in: CGRect(origin: .zero, size: size))
                self.block(shape, without: shape.mouthfuls[...], in: context)
            }
            Canvas { context, size in
                let shape = self.shape(in: CGRect(origin: .zero, size: size))
                context.clip(to: Path { path in shape.mouthfuls.forEach { path.addPath($0) } })
                self.block(shape, without: [], in: context)
            }
            .opacity(self.bite.opacity)
        }
    }

    private func draw(
        _ chews: BiteChews,
        at now: TimeInterval,
        in context: inout GraphicsContext,
        block: CGRect,
        room: CGRect,
    ) {
        let shape = self.shape(in: block)
        // A part that couldn't go, or a smaller window, leaves fewer bites than have gone in.
        let done = min(chews.done(at: now), shape.count)

        var left = context
        let jolt = chews.jolt(at: now, toward: self.away)
        left.translateBy(x: jolt.width, y: jolt.height)
        self.block(shape, without: shape.mouthfuls.prefix(done), in: left)

        for bite in chews.moving(at: now) where bite <= shape.count {
            let noise = BiteNoise(item: self.bite.item, bite: bite)
            let edge = shape.crumbEdge(bite)
            let bounds = Path { $0.addLines(edge) }.boundingRect
            if !edge.isEmpty, let flight = chews.flight(
                of: bite,
                at: now,
                from: CGPoint(x: bounds.midX, y: bounds.midY),
                away: self.away,
                spin: noise.value(5) * 2 - 1,
            ) {
                var chunk = context
                chunk.opacity = flight.opacity
                chunk.concatenate(flight.transform)
                chunk.clip(to: shape.mouthfuls[bite - 1])
                self.block(shape, without: shape.mouthfuls.prefix(bite - 1), in: chunk)
            }
            if let age = chews.age(of: bite, at: now) {
                // Away from the far corner, so they fly out of the bite.
                let crumbs = BiteCrumbs(
                    edge: edge,
                    center: CGPoint(x: block.maxX, y: block.maxY),
                    noise: noise,
                    room: room,
                )
                crumbs.draw(at: age, color: Palette.color(self.bite.item), in: context)
            }
        }
    }

    /// The block as the chart draws it, with `eaten` cut out and an edge along the cut.
    private func block(_ shape: BlockShape, without eaten: ArraySlice<Path>, in context: GraphicsContext) {
        context.drawLayer { layer in
            let outline = Path(roundedRect: shape.block, cornerRadius: 6)
            // A layer of its own: clipped too, the cuts would leave a faint line at the block's edge.
            layer.drawLayer { whole in
                whole.clip(to: outline)
                whole.fill(outline, with: .color(self.fill))
                // Half of each line falls outside what stays.
                for line in [outline] + eaten {
                    whole.stroke(line, with: .color(self.edge), lineWidth: 2 * self.edgeWidth)
                }
            }
            layer.blendMode = .destinationOut
            for mouthful in eaten {
                layer.fill(mouthful, with: .color(.black))
            }
        }
    }

    private func shape(in block: CGRect) -> BlockShape {
        BlockShape(bite: self.bite, in: block)
    }
}
