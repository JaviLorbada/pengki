import SwiftUI

/// The segments a clean eats, over the outer ring. A view of its own:
/// while a clean deletes an item they move ten times a second, and only
/// they redraw, not the chart under them.
struct RingBitesView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(RingBitesViewModel.self) private var bites
    let contrast: ChartContrast
    let innerRatio: Double
    /// Once the ring has shown, so the bites that come after move, and the
    /// ones it came back to don't go in again.
    @State private var isOnScreen = false

    var body: some View {
        // The stack is there with no bites in it, so it appears with the ring.
        ZStack {
            ForEach(self.overview.ringBites) { bite in
                RingBiteView(
                    bite: bite,
                    color: Palette.color(bite.item),
                    alpha: self.overview.isShown(bite.item) ? 1 : self.contrast.dimmed,
                    innerRatio: self.innerRatio,
                    gap: self.contrast.ringGap,
                    ringWasThere: self.isOnScreen,
                    bites: self.bites,
                )
                .transition(.identity)
                .animation(Motion.bite, value: bite.eaten)
                // Tooth marks on the rest of a segment go as the ring starts to close up over them.
                .opacity(bite.isPart && !self.overview.isCleaning ? 0 : 1)
                .animation(Motion.healing, value: self.overview.isCleaning)
                // The next clean starts afresh: an item it takes more of has none of these bites in.
                .id(self.overview.cleanNumber)
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            self.isOnScreen = true
        }
    }
}
