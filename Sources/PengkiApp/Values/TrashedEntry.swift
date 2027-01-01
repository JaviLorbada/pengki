import PengkiKit

/// An entry of the Android screens moved to the Trash, and where it is there,
/// for Put Back.
struct TrashedEntry {
    let entry: AndroidEntry
    let removed: [CleanOutcome.Removed]
}
