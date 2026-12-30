import PengkiKit

/// What a scan found, as the overview, the marks and the kept folders read it.
///
/// `ScanModel` conforms. `OverviewViewModel`, `MarksModel`,
/// `KeptFoldersViewModel`, `BiggestThingsViewModel`, `CleanedViewModel` and
/// `MenuBarViewModel` take it, so their tests hand them a fake with the rows
/// they need instead of a scan; `ReclaimableSpaceIntent` reads it. `Sendable`
/// because an App Intent, which isn't on the main actor, keeps it.
@MainActor
protocol ScanResults: AnyObject, Sendable {
    /// The items scanned, in the order they are measured. It changes only as
    /// a scan starts, not with every size as the tally does.
    var scanOrder: [Item] { get }
    /// The rows' order, totals and weights.
    var tally: Tally { get }
    /// What the status lines are written from.
    var statusFacts: StatusText.Facts { get }
    /// Whether a clean holds the rows.
    var isCleaning: Bool { get }
    /// How many times a clean or a put back has taken the rows: a number for each.
    var cleansBegun: Int { get }
    /// Whether a clean or a Put Back can start: nothing else has the rows.
    var canBeginCleaning: Bool { get }
    /// While deleting `item`, how much of its size is gone so far; 0 otherwise.
    func removedBytes(of item: Item) -> Int64
    /// The same of all that the clean takes, folders that don't count too.
    func removedInAll(of item: Item) -> Int64
    /// `path` with the home folder as `~`.
    func tilde(_ path: String) -> String
}
