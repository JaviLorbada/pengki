import PengkiKit

/// A row of the menu bar panel.
struct PanelCache: Identifiable, Equatable {
    let family: Family
    /// Nil until something is known of it, and when its size can't be told.
    let kilobytes: Int64?

    var id: Family {
        self.family
    }
}
