import PengkiKit

/// A cache under the Cleaned screen's chart, whose colors it explains.
struct CleanedCache: Equatable, Identifiable {
    let family: Family
    /// "11.6 GB", "At least 1.2 GB" or "Unknown"; nil when nothing of it was
    /// cleaned in the days on show.
    let size: String?

    var id: Family {
        self.family
    }
}
