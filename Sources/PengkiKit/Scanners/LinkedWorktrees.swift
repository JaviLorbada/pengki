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
}
