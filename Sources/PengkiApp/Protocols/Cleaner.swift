import PengkiKit

/// What cleans the home scanned and puts back what went to the Trash: the
/// kit's `Engine`, as a clean sees it. A clean gets one only by taking the
/// rows, from `ScanRows.beginCleaning()`, so nothing is cleaned or put back
/// while a scan or another clean runs.
///
/// `Engine` conforms, and `RecordingCleaner`, which writes down what it took.
/// `CleaningModel` uses it; its tests hand it a fake that never touches the disk.
protocol Cleaner: Sendable {
    /// Cleans one scanned item, to the Trash or for good. `progress` gets what
    /// is gone so far, from any thread.
    func clean(
        _ result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)?,
    ) async -> CleanOutcome
    /// Cleans some parts of a scanned item: some of its folders, or parts of DerivedData.
    func clean(
        _ parts: Set<ItemPart>,
        of result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)?,
    ) async -> PartsCleanOutcome
    /// Moves a folder Xcode didn't make, picked by itself, to the Trash.
    /// `told` is what the question said of it, and of which folder.
    func clean(_ folder: UnrecognizedFolder, of result: ItemResult, told: FolderCheck) async -> CleanOutcome
    /// Moves what a clean put in the Trash back where it was.
    func putBack(_ outcome: CleanOutcome) async -> PutBackOutcome
}

extension Engine: Cleaner {}
