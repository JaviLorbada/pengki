import PengkiKit

/// A row's piece of the menu bar panel's ring.
struct PanelSlice: Identifiable, Equatable {
    enum Tone: Equatable {
        /// Clean takes it.
        case ticked
        case unticked
        /// What the last scan found, until this one reaches it.
        case lastScan
    }

    let family: Family
    /// Of the whole ring, with small ones drawn larger (`ChartScale`).
    let share: Double
    /// How much of that the bites of a clean are drawn on, and the ring not.
    let eaten: Double
    let tone: Tone

    var id: Family {
        self.family
    }
}
