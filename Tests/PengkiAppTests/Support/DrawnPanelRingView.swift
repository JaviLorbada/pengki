import SwiftUI
@testable import PengkiApp

/// The menu bar panel's ring as its model has it, on a plain ground.
struct DrawnPanelRingView: View {
    let menuBar: MenuBarViewModel
    /// Without them nothing moves over it, as with Reduce Motion.
    var hasBites = true

    var body: some View {
        PanelRingView(caches: self.menuBar.caches, cleanNumber: self.menuBar.cleanNumber) {
            let meal = self.menuBar.meal
            return RingMeal(
                bites: self.hasBites ? meal.bites : [],
                isCleaning: meal.isCleaning,
                cleanNumber: meal.cleanNumber,
            )
        }
        .foregroundStyle(.black)
        .background(.white)
    }
}
