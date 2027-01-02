import SwiftUI

/// Keeps the window still while the menu bar panel cleans: what the clean
/// changes in it shows at once. Each frame of its motion takes the time of
/// several of the panel's, and the bites in the panel stand still meanwhile.
struct StillWindow: ViewModifier {
    @Environment(CleaningModel.self) private var cleaning

    func body(content: Content) -> some View {
        let stillness = Stillness(cleaning: self.cleaning)
        content
            .environment(\.stillness, stillness)
            .transaction { transaction in
                if stillness.isStill {
                    transaction.animation = nil
                    transaction.disablesAnimations = true
                }
            }
    }
}

extension EnvironmentValues {
    /// Whether what a clean bites off is just gone, with no bite going in.
    @Entry var stillness = Stillness()
}
