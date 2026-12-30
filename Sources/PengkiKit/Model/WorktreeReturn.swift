/// What putting a worktree back did.
public enum WorktreeReturn: Sendable, Equatable {
    case back
    /// Its files are back, but git didn't answer or refused, or the branch it
    /// had moved on, so that branch and its lock may not be.
    case incomplete
    /// Its files are back, but git forgot it meanwhile, as `git worktree
    /// prune` makes it do, and no longer takes the folder for a worktree.
    case forgotten
    /// Something new is in its place, so it is still in the Trash.
    case replaced
    /// It surely left the Trash, as when that is emptied.
    case missing
    /// It didn't come, or Pengki can't tell where it is. It may another time.
    case failed
}
