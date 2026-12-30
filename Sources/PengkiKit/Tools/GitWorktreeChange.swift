/// A change git makes around a worktree's way to the Trash or back.
public enum GitWorktreeChange: Sendable, Equatable {
    /// A branch where the worktree is, which keeps commits no other has.
    case makeBranch(String, worktree: String)
    /// Deletes a branch, unless it has a commit the worktree doesn't.
    case deleteBranch(String, worktree: String)
    /// Writes its index again. Git forgets a worktree whose folder is gone
    /// once its index is three months old, so an old one would go at once.
    case renewIndex(worktree: String)
    /// Leaves the branch, so another folder can check it out. By git's own
    /// folder for the worktree, as the worktree is in the Trash by then.
    case leaveBranch(gitFolder: String)
    /// Checks the branch out again, running no hook. Git refuses one that
    /// another folder has checked out since, or that has a file now where the
    /// worktree holds one git ignores.
    case takeBranch(String, worktree: String)
    case lock(String, reason: String, repository: String)
    case unlock(String, repository: String)

    var arguments: [String] {
        switch self {
        case let .makeBranch(branch, worktree):
            ["-C", worktree, "branch", branch]
        case let .deleteBranch(branch, worktree):
            ["-C", worktree, "branch", "-d", branch]
        case let .renewIndex(worktree):
            ["-C", worktree, "update-index", "--force-write-index"]
        case let .leaveBranch(gitFolder):
            ["--git-dir=\(gitFolder)", "update-ref", "--no-deref", "HEAD", "HEAD"]
        case let .takeBranch(branch, worktree):
            ["-C", worktree, "-c", "core.hooksPath=/dev/null", "switch", "-q", "--no-overwrite-ignore", branch]
        case let .lock(worktree, reason, repository):
            ["-C", repository, "worktree", "lock"] + (reason.isEmpty ? [] : ["--reason", reason]) + [worktree]
        case let .unlock(worktree, repository):
            ["-C", repository, "worktree", "unlock", worktree]
        }
    }
}
