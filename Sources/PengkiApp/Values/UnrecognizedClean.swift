import PengkiKit

/// Folders Xcode didn't make that cleans moved to the Trash since the scan,
/// which the inspector reports and can put back.
struct UnrecognizedClean {
    /// Each folder with the clean that took it.
    let taken: [(folder: UnrecognizedFolder, outcome: CleanOutcome)]

    /// "1 folder", "3 folders".
    var summary: String {
        self.taken.count == 1 ? "1 folder" : "\(self.taken.count) folders"
    }
}
