/// The search for build folders in the git worktrees no project folder
/// holds, as coding agents keep them in hidden folders of their own.
struct WorktreeSearch: Sendable {
    let folders: ProjectSearch
    /// What each worktree it goes through is called, by its resolved folder.
    private let names: [String: String]
    /// Whether git couldn't list the worktrees of a repository, or one of them
    /// can't be opened.
    private let missesWorktrees: Bool

    /// Nil when there is nothing more to search, and no worktree was missed.
    init?(_ linked: LinkedWorktrees, in context: ScanContext) async {
        // The search through a project folder was in the worktrees it holds,
        // and what is in Caches is other items' to take whole, or not Pengki's.
        let caches = "\(context.policy.homeReal)/Library/Caches"
        var outside = linked.outside(context.projects.roots + [caches])
        var claimed = context.projects.roots
        if !outside.worktrees.isEmpty {
            // Everything in DerivedData goes, and counts, with it.
            let derivedData = await DerivedDataScanner().collect(in: context)
            outside = outside.outside(derivedData)
            claimed += derivedData
        }
        guard !outside.worktrees.isEmpty || linked.missesSome else {
            return nil
        }

        self.folders = ProjectSearch(
            // One inside another is on the outer one's walk, or in a build folder there.
            roots: outside.worktrees.map(\.real).filter { folder in
                !outside.worktrees.contains { folder.hasBytePrefix("\($0.real)/") }
            },
            claimed: Set(claimed),
            config: context.config,
            policy: context.policy,
            walker: context.dependencies.walker,
            warn: context.warn,
        )
        self.names = Dictionary(outside.worktrees.map { ($0.real, $0.name) }) { first, _ in first }
        self.missesWorktrees = linked.missesSome
    }

    /// Whether there may be more folders than it found, once it has handed
    /// over the last one.
    var hasMissedFolders: Bool {
        self.missesWorktrees || self.folders.hasMissedFolders
    }

    /// What the worktree `folder` is in is called: the innermost one.
    func worktree(of folder: String) -> String {
        let project = FileSystem.dirname(folder)
        var parent = project
        while parent != "/", self.names[parent] == nil {
            parent = FileSystem.dirname(parent)
        }
        return self.names[parent] ?? FileSystem.basename(project)
    }
}
