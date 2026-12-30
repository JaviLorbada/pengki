/// What removing a worktree did.
public enum WorktreeRemoval: Sendable, Equatable {
    /// Git removed it: it held nothing to lose.
    case removed
    /// It is in the Trash, with all it held.
    case trashed(TrashedWorktree)
    /// It stays: it holds more than was accepted, so someone has to be asked
    /// again.
    case holdsMore(WorktreeLoss)
    /// Another folder took its place since it was checked. The warning says
    /// so, and where that one is when it couldn't go back.
    case kept(warning: String)
    case failed

    /// Whether it is no longer where it was.
    public var isGone: Bool {
        switch self {
        case .removed,
             .trashed:
            true
        case .holdsMore,
             .kept,
             .failed:
            false
        }
    }
}
