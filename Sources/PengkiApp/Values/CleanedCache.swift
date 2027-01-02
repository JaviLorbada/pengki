/// A cache, or the other big things, under the Cleaned screen's chart, whose
/// colors it explains.
struct CleanedCache: Equatable, Identifiable {
    let group: CleanedGroup
    /// "11.6 GB", "At least 1.2 GB" or "Unknown"; nil when nothing of it was
    /// cleaned in the days on show.
    let size: String?

    var id: CleanedGroup {
        self.group
    }
}
