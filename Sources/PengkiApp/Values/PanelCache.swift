import PengkiKit

/// A row of the menu bar panel.
struct PanelCache: Identifiable, Equatable {
    enum State: Equatable {
        /// Clean takes it while it's on.
        case box(isOn: Bool)
        /// All there was went in a clean, and nothing was measured since.
        case cleaned
    }

    let family: Family
    /// Nil until something is known of it, and when its size can't be told.
    let kilobytes: Int64?
    let state: State

    var id: Family {
        self.family
    }
}
