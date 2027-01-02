import SwiftUI
@testable import PengkiApp

/// The menu bar panel's ring as its model has it, on a plain ground.
struct DrawnPanelRingView: View {
    let menuBar: MenuBarViewModel

    var body: some View {
        PanelRingView(caches: self.menuBar.caches, cleanNumber: self.menuBar.cleanNumber) { self.menuBar.meal }
            .foregroundStyle(.black)
            .background(.white)
    }
}
