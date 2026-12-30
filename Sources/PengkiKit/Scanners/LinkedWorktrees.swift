/// The linked worktrees git lists for the repositories in the project
/// folders.
struct LinkedWorktrees: Sendable {
    /// One of them, whose folder is there and inside the home folder.
    struct Worktree: Sendable {
        /// As git lists it.
        let entry: GitWorktreeList.Entry
        /// Its folder, resolved.
        let real: String
        /// The repository it belongs to.
        let repository: String

        /// What the listing calls it.
        var name: String {
            WorktreeName(path: self.real, repository: self.repository).text
        }
    }

    /// Each once, in the order git lists them.
    let worktrees: [Worktree]
    /// Those in the home folder that can't be opened, resolved.
    let closed: [String]
    /// Whether git couldn't list all the worktrees of a repository that may
    /// have some, or a worktree doesn't say which repository that is.
    let missesSome: Bool

    /// Those that aren't, and aren't in, one of `folders`, resolved.
    func outside(_ folders: [String]) -> LinkedWorktrees {
        func isOutside(_ path: String) -> Bool {
            !folders.contains { "\(path)/".hasBytePrefix("\($0)/") }
        }
        return LinkedWorktrees(
            worktrees: self.worktrees.filter { isOutside($0.real) },
            closed: self.closed.filter(isOutside),
            missesSome: self.missesSome,
        )
    }
}
