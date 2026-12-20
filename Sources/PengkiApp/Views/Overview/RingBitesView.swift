import SwiftUI

/// The segments a clean eats, over the outer ring. A view of its own:
/// while a clean deletes an item they move ten times a second, and only
/// they redraw, not the chart under them.
struct RingBitesView: View {
    @Environment(OverviewViewModel.self) private var overview
    let contrast: ChartContrast
    let innerRatio: Double

    var body: some View {
        ForEach(self.overview.ringBites) { bite in
            RingBiteView(
                bite: bite,
                color: Palette.color(bite.item),
                alpha: self.overview.isShown(bite.item) ? 1 : self.contrast.dimmed,
                innerRatio: self.innerRatio,
                gap: self.contrast.ringGap,
            )
            .transition(.identity)
            .animation(Motion.bite, value: bite.eaten)
        }
        .allowsHitTesting(false)
    }
}
