import PengkiKit

/// An entry of the Android screens moved to the Trash, and where it is there,
/// for Put Back.
struct TrashedEntry {
    let entry: AndroidEntry
    let removed: [CleanOutcome.Removed]

    /// Whether the emulator or folder itself is in the Trash, not only a file
    /// of an emulator's that couldn't come back when the rest stayed.
    var isWhole: Bool {
        self.removed.contains { $0.original == self.entry.path }
    }
}
