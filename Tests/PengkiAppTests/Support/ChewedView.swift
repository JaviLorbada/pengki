import SwiftUI
@testable import PengkiApp

/// The bites of a clean as a test sets it, which draw nothing but note what they would.
struct ChewedView: View {
    let clean: ChewedClean
    let bites: RingBitesViewModel

    var body: some View {
        ChewingView(taken: self.clean.taken, chews: BiteChews(), bites: self.bites) { chews, now, _, _, _ in
            self.clean.drawn.add(chews, at: now)
        }
    }
}
