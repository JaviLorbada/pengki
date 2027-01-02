import PengkiKit
import SwiftUI

/// The blocks a clean eats, over the others, where the chart had them as
/// the clean began. A view of its own, as the ring's is: while a clean
/// deletes an item only they redraw.
struct BlockBitesView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    @Environment(RingBitesViewModel.self) private var bites
    let size: CGSize
    let contrast: ChartContrast
    /// Once the blocks have shown, so the bites that come after move, and
    /// the ones they came back to don't go in again.
    @State private var isOnScreen = false

    var body: some View {
        let bites = Dictionary(uniqueKeysWithValues: self.overview.blockBites.map { ($0.item, $0) })
        let cells = self.scan.tally.blockCells(in: self.size, keepingCleaned: true)
        // The stack is there with no bites in it, so it appears with the blocks.
        ZStack(alignment: .topLeading) {
            ForEach(BlocksChartView.drawnCells(cells), id: \.id) { cell in
                if let bite = bites[cell.id] {
                    let count = BlockShape(bite: bite, in: cell.frame).count
                    let selected = self.overview.selection == cell.id
                    BlockBiteView(
                        bite: bite,
                        fill: self.contrast.blockFill(cell.id, selected: selected),
                        edge: self.contrast.blockEdge(cell.id, selected: selected),
                        edgeWidth: self.contrast.blockEdgeWidth,
                        chews: BiteChews(alreadyIn: self.isOnScreen ? 0 : bite.taken(of: count)),
                        bites: self.bites,
                    )
                    .frame(width: cell.frame.width, height: cell.frame.height)
                    .offset(x: cell.frame.minX, y: cell.frame.minY)
                    .transition(.identity)
                    .animation(Motion.bite, value: bite.eaten)
                    .opacity(self.overview.isListed(cell.id) ? 1 : self.contrast.dimmed)
                    // What stays goes back to being drawn by its block, as the blocks close up.
                    .opacity(bite.portion < 1 && !self.overview.isCleaning ? 0 : 1)
                    .animation(Motion.healing(), value: self.overview.isCleaning)
                    // The next clean starts afresh: an item it takes more of has none of these bites in.
                    .id(self.overview.cleanNumber)
                }
            }
        }
        .frame(width: self.size.width, height: self.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            self.isOnScreen = true
        }
    }
}
