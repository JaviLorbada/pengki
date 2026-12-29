/// What removing a worktree did.
public enum WorktreeRemoval: Sendable, Equatable {
    /// Git removed it: it held nothing to lose.
    case removed
    /// It is in the Trash, with all it held.
    case trashed(TrashedWorktree)
    /// It stays: it holds more than was accepted, so someone has to be asked
    /// again.
    case holdsMore(WorktreeLoss)
    case failed

    /// Whether it is no longer where it was.
    public var isGone: Bool {
        switch self {
        case .removed,
             .trashed:
            true
        case .holdsMore,
             .failed:
            false
        }
    }
}
