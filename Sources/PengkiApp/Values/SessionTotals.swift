/// What this session's cleans took, in the Trash and for good, less what a
/// Put Back returned.
struct SessionTotals: Equatable {
    let trashedKilobytes: Int64
    let deletedKilobytes: Int64

    init(trashedKilobytes: Int64 = 0, deletedKilobytes: Int64 = 0) {
        self.trashedKilobytes = trashedKilobytes
        self.deletedKilobytes = deletedKilobytes
    }

    /// With what one more clean took.
    func adding(_ kilobytes: Int64, inTrash: Bool) -> SessionTotals {
        SessionTotals(
            trashedKilobytes: self.trashedKilobytes + (inTrash ? kilobytes : 0),
            deletedKilobytes: self.deletedKilobytes + (inTrash ? 0 : kilobytes),
        )
    }

    /// Without what came back from the Trash.
    func puttingBack(_ kilobytes: Int64) -> SessionTotals {
        SessionTotals(
            trashedKilobytes: max(0, self.trashedKilobytes - kilobytes),
            deletedKilobytes: self.deletedKilobytes,
        )
    }
}
