import SwiftUI
@testable import PengkiApp

/// The bites of a clean as a test sets it, which draw nothing but count each time they would.
struct ChewedView: View {
    let clean: ChewedClean
    let bites: RingBitesViewModel

    var body: some View {
        ChewingView(taken: self.clean.taken, chews: BiteChews(), bites: self.bites) { _, _, _, _, _ in
            self.clean.draws.add()
        }
    }
}
