import Foundation
import PengkiKit

/// The scan's rows as a clean changes or restores them. A clean takes the lock
/// with `beginCleaning()`, which hands it the `Cleaner`, and gives it back
/// with `endCleaning(warnings:)`.
///
/// `ScanModel` conforms, and only it changes the rows. `CleaningModel`
/// takes it.
@MainActor
protocol ScanRows: AnyObject {
    var rows: [Item: ScanRow] { get }
    var isScanning: Bool { get }
    var isCleaning: Bool { get }
    /// When it is, as the window tells how long ago something was.
    var now: Date { get }

    /// Whether `folder`, which Xcode didn't make, is or holds a git
    /// repository, and which folder it is. Cancelling the task stops the search.
    func check(_ folder: UnrecognizedFolder) async -> FolderCheck
    /// The name of a program at work in each of `folders` right now, by
    /// folder, as far as Pengki can tell.
    func programs(in folders: [String]) async -> [String: String]
    /// Hands over the rows and a cleaner when scanning, cleaning and listing
    /// removal are idle and there is a home.
    func beginCleaning() -> (any Cleaner)?
    /// Gives the rows back, with the free space measured again and the
    /// results kept for the next launch; `warnings` join the scan's.
    func endCleaning(warnings: [String])
    /// `item`'s row starts cleaning; `kilobytes` is what it will take, when
    /// only parts of it go, and `uncounted` what it takes besides, of folders
    /// that don't count.
    func startCleaning(_ item: Item, kilobytes: Int64?, uncounted: Int64)
    /// While deleting, how much of `item` is gone so far.
    func cleaningProgress(_ item: Item, _ progress: DeleteProgress)
    /// The whole of `item` went, with `outcome`; nil when nothing was removed.
    func finishCleaning(_ item: Item, outcome: CleanOutcome?)
    /// Parts of `item` went, and `left` is what remains of it. `took` is the
    /// size of what the clean removed, without what was already gone.
    func finishCleaningParts(_ item: Item, left: ItemResult, took: Int64)
    /// What cleaning `item` moved to the Trash came back.
    func putBack(_ item: Item)
    /// Parts of `item` came back from the Trash, and it is `whole` again.
    func putBackParts(_ item: Item, whole: ItemResult)
    /// Measures `item` again, alone, once folders the scan never saw came
    /// back; without a row, there is nothing to do.
    func measureAgain(_ item: Item) async
    /// `path` with the home folder as `~`.
    func tilde(_ path: String) -> String
}

extension ScanRows {
    /// `folders` by path, each with what a search of it found; cancelling
    /// the task stops at the one it is on.
    func checked(_ folders: Set<UnrecognizedFolder>) async -> [CheckedFolder] {
        var checked: [CheckedFolder] = []
        for folder in folders.sorted(by: { $0.path < $1.path }) where !Task.isCancelled {
            await checked.append(CheckedFolder(folder: folder, check: self.check(folder)))
        }
        return checked
    }
}
