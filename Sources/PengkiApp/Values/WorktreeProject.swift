import PengkiKit

/// A repository and its worktrees, a section of the Worktrees list.
struct WorktreeProject: Equatable, Identifiable {
    /// The repository's folder.
    let path: String
    /// Its name, with its parent folder's when another project has the same.
    let name: String
    /// In the listing's order, the largest first.
    let worktrees: [GitWorktree]

    var id: String {
        self.path
    }

    var kilobytes: Int64 {
        self.worktrees.reduce(0) { $0 + $1.kilobytes }
    }

    /// Beside its name: "3 worktrees, 1.2 GB".
    var note: String {
        let count = self.worktrees.count == 1 ? "1 worktree" : "\(self.worktrees.count) worktrees"
        return "\(count), \(SizeText.of(kilobytes: self.kilobytes))"
    }
}
