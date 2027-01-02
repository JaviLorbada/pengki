import PengkiKit
import SwiftUI

/// The segments a clean eats, over the overview's outer ring or the menu bar
/// panel's. A view of its own: while a clean deletes an item they move ten
/// times a second, and only they redraw, not the chart under them.
struct RingBitesView: View {
    @Environment(RingBitesViewModel.self) private var bites
    let contrast: ChartContrast
    let innerRatio: Double
    /// How large a bite and its crumbs are drawn, next to the overview's.
    var scale = 1.0
    /// Room around the ring for the chunks to fly and the crumbs to fall in.
    var margin = 56.0
    /// How many seconds after the meal the ring starts to close up.
    var closesAfter = 0.9
    /// How a segment looked in the ring.
    let look: (Item) -> (color: Color, alpha: Double)
    /// Read here, for only this view to redraw as it moves.
    let meal: () -> RingMeal
    /// Once the ring has shown, so the bites that come after move, and the
    /// ones it came back to don't go in again.
    @State private var isOnScreen = false

    var body: some View {
        let meal = self.meal()
        // The stack is there with no bites in it, so it appears with the ring.
        ZStack {
            ForEach(meal.bites) { bite in
                let look = self.look(bite.item)
                RingBiteView(
                    bite: bite,
                    color: look.color,
                    alpha: look.alpha,
                    innerRatio: self.innerRatio,
                    gap: self.contrast.ringGap,
                    scale: self.scale,
                    margin: self.margin,
                    ringWasThere: self.isOnScreen,
                    bites: self.bites,
                )
                .transition(.identity)
                .animation(Motion.bite, value: bite.eaten)
                // Tooth marks on the rest of a segment go as the ring starts to close up over them.
                .opacity(bite.isPart && !meal.isCleaning ? 0 : 1)
                .animation(Motion.healing(after: self.closesAfter), value: meal.isCleaning)
                // The next clean starts afresh: an item it takes more of has none of these bites in.
                .id(meal.cleanNumber)
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            self.isOnScreen = true
        }
    }
}
