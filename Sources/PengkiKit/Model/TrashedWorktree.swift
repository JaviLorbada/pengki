/// A worktree in the Trash, and what puts it back as it was.
public struct TrashedWorktree: Sendable, Equatable, Identifiable {
    public let worktree: GitWorktree
    /// The branch made for commits no other branch held; nil when it had none.
    public let keptBranch: String?
    let folder: CleanOutcome.Removed
    /// The branch it had checked out, which others can check out meanwhile;
    /// nil when it had none, or stays on it.
    let branch: String?
    let lock: String?

    public var id: String {
        self.worktree.id
    }
}
