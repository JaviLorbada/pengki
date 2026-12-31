/// Folders with clones of packages as a scan lists them: one with the commits
/// of a git worktree is left out with a warning, or for the app listed with
/// the others and flagged.
struct KeptForWorktrees {
    /// Those the scan lists, in their order.
    let listed: [String]
    private let worktrees: [String: CloneWorktrees]

    init(_ folders: [String], in context: ScanContext) {
        guard context.config.keepsFoldersWithRepositories else {
            (self.listed, self.worktrees) = (folders, [:])
            return
        }

        let worktrees = Dictionary(folders.map { ($0, CloneWorktrees(in: $0, files: context.files)) }) { first, _ in
            first
        }
        self.worktrees = worktrees
        guard !context.config.listsKeptFolders else {
            self.listed = folders
            return
        }

        self.listed = folders.filter { folder in
            guard let warning = worktrees[folder]?.reasonToKeep(folder, told: nil, policy: context.policy) else {
                return true
            }

            context.warn(warning)
            return false
        }
    }

    private init(listed: [String], worktrees: [String: CloneWorktrees]) {
        self.listed = listed
        self.worktrees = worktrees
    }

    /// Those of them that are `isIncluded`.
    func filter(_ isIncluded: (String) -> Bool) -> KeptForWorktrees {
        KeptForWorktrees(listed: self.listed.filter(isIncluded), worktrees: self.worktrees)
    }

    /// The flagged ones among `listed`, `measured` in the same order.
    func kept(_ measured: [Measurement]) -> [KeptFolder] {
        zip(self.listed, measured).compactMap { self.worktrees[$0]?.kept($0, kilobytes: $1.kilobytes) }
    }
}
