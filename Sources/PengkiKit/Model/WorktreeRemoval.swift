/// What removing a worktree did.
public enum WorktreeRemoval: Sendable, Equatable {
    /// Git removed it.
    case removed
    /// It stays: other disks are mounted in it, at these places, and git would
    /// empty them. Nil when macOS couldn't tell.
    case holdsDisks([String]?)
    case failed
}
