import SwiftUI

/// What is left of an item's segment of the outer ring while a clean eats
/// it, drawn over the chart, which leaves the segment out meanwhile: it
/// fades as the clean goes.
struct RingBiteView: View {
    let bite: RingBite
    let color: Color
    /// Less than 1 while another item is selected, as the chart dims it.
    let alpha: Double
    let innerRatio: Double
    let gap: CGFloat
    /// Rounded as the chart rounds its segments' corners.
    private let corner = 2.0

    var body: some View {
        Canvas { context, size in
            let segment = BiteShape(
                bite: self.bite,
                in: CGRect(origin: .zero, size: size),
                innerRatio: self.innerRatio,
                inset: self.corner,
                gap: self.gap,
            )
            .segment
            context.fill(segment, with: .color(self.color))
            context.stroke(
                segment,
                with: .color(self.color),
                style: StrokeStyle(lineWidth: 2 * self.corner, lineJoin: .round),
            )
        }
        .opacity(self.bite.opacity * self.alpha)
    }
}
