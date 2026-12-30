/// The search for build folders in the git worktrees no project folder
/// holds, as coding agents keep them in hidden folders of their own.
struct WorktreeSearch: Sendable {
    let folders: ProjectSearch
    /// What each worktree it goes through is called, by its resolved folder.
    private let names: [String: String]
    /// Whether git couldn't list the worktrees of a repository, or one of them
    /// it would go through can't be opened.
    private let missesWorktrees: Bool

    /// Nil when there is nothing more to search, and no worktree was missed.
    init?(_ linked: LinkedWorktrees, in context: ScanContext) async {
        // What is in Caches is other items' to take whole, or not Pengki's.
        let caches = FileSystem.resolved("\(context.policy.homeReal)/Library/Caches")
        let kept = linked.outside([caches])
        let isNeeded = !kept.closed.isEmpty || !kept.outside(context.projects.roots).worktrees.isEmpty
        // Everything in DerivedData goes, and counts, with it.
        let derivedData = isNeeded ? await DerivedDataScanner().collect(in: context) : []
        let searched = kept.outside(derivedData)
        for worktree in searched.closed {
            context.warn(
                "Couldn't open the worktree \(context.policy.tilde(worktree)), so build folders in it may be missing.",
            )
        }
        // The search through a project folder was in the worktrees it holds,
        // though it says nothing about a closed one.
        let outside = searched.outside(context.projects.roots)
        // The walk keeps out of Caches too, which can be a link into a
        // worktree, and of the closed ones just named.
        let claimed = context.projects.roots + derivedData + [caches] + searched.closed
        let missesSome = linked.missesSome || !searched.closed.isEmpty
        guard !outside.worktrees.isEmpty || missesSome else {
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
        self.missesWorktrees = missesSome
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
