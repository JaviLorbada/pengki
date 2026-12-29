/// What putting a worktree back did.
public enum WorktreeReturn: Sendable, Equatable {
    case back
    /// Its files are back, but git forgot it meanwhile, as `git worktree
    /// prune` makes it do, and no longer takes the folder for a worktree.
    case forgotten
    case failed
}
