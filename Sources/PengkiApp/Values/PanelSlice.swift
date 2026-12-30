/// A row's piece of the menu bar panel's ring.
struct PanelSlice: Identifiable, Equatable {
    enum Tone: Equatable {
        /// Clean takes it.
        case ticked
        case unticked
        /// What the last scan found, until this one reaches it.
        case lastScan
    }

    let entry: PanelEntry
    /// Of the whole ring, with small ones drawn larger (`ChartScale`).
    let share: Double
    let tone: Tone

    var id: PanelEntry {
        self.entry
    }
}
