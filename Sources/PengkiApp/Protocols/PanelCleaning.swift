import PengkiKit

/// A clean as the menu bar panel asks for it, with or without a window open.
///
/// `CleaningModel` conforms. `MenuBarViewModel` takes it.
@MainActor
protocol PanelCleaning: AnyObject {
    /// Whether the window has nothing else to ask or say, and nothing is
    /// being cleaned.
    var canAsk: Bool { get }
    /// Asks to move `items` to the Trash, in the window: to quit Xcode first,
    /// or to confirm, when needed. Its toggle changes nothing here either, and
    /// one that can't come back from the Trash isn't asked about.
    func requestTrash(_ items: [Item]) async
    /// Moves `items` to the Trash without a question, whatever the window's
    /// toggle says. One that can't come back from there stays, and so does one
    /// with a folder kept for its git repository or a worktree's commits.
    func trash(_ items: [Item]) async
    /// How much of `items` the panel's last clean moved to the Trash and can
    /// be put back; nil when none can.
    func kilobytesInTrash(of items: [Item]) -> Int64?
    /// Moves that back where it was. The window says what couldn't come.
    func putBack(_ items: [Item]) async
}
