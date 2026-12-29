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
    /// Whether git couldn't list the worktrees of a repository that has some,
    /// or one of them in the home folder can't be opened.
    let missesSome: Bool

    /// Those that aren't, and aren't in, one of `folders`, resolved.
    func outside(_ folders: [String]) -> LinkedWorktrees {
        LinkedWorktrees(
            worktrees: self.worktrees.filter { worktree in
                !folders.contains { "\(worktree.real)/".hasBytePrefix("\($0)/") }
            },
            missesSome: self.missesSome,
        )
    }
}
