import Synchronization
import System

/// Finds folders by name in the project folders, handing each over as soon
/// as it's found. It never follows symlinks, and never descends into a
/// match, `~/Library` or a pruned folder.
///
/// Run under the original script's name it walks once per name, as the
/// script's `find ROOT \( -path ~/Library -o -name .git -o -name node_modules
/// -o -name Pods -o -name DerivedData \) -prune -o -type d -name NAME -prune
/// -print`. As pengki it also keeps out of every other build folder, so a
/// folder inside another, like a node_modules in Gradle's build folder,
/// counts only as part of it. Every name it looks for is then pruned, so
/// each name's walk would go through the same folders: one walk finds them
/// all, each name's in the order its own walk would, and every `.git` on the
/// way, for the worktree listing.
actor ProjectSearch {
    let roots: [String]
    let library: String
    /// Never descended into. A search for one of them still finds it.
    let pruned: Set<String>
    /// The names one walk finds together; any other name gets a walk of its own.
    let sharedNames: Set<String>
    /// Whether to go through a linked worktree that has the name of a build
    /// folder: it holds someone's work, and build folders of its own. The
    /// script takes it for one.
    private let tellsWorktrees: Bool
    /// How long the walk waits on one root before it leaves the rest of it
    /// out; nil waits as long as the disk takes.
    let timeLimit: Duration?
    /// The project folders and what DerivedData's item has, in a search
    /// through worktrees: they count there, so this one keeps out of them. Nil
    /// in the project folders' own.
    private let claimed: Set<String>?
    private let walker: any FolderWalking
    /// Hears of each folder macOS kept the walk from; nil, nothing is said.
    private let guarded: (@Sendable (GuardedFolder) -> Void)?
    private let missedFolders = Mutex<Set<GuardedFolder>>([])
    /// What makes a folder a repository, a linked worktree or a submodule.
    private let gitName = ".git"
    /// The walk each name's callers listen to, while it can still be joined.
    private var searches: [String: (found: FoundFolders, walk: Task<Void, Never>)] = [:]

    /// What the bash script's find never descends into.
    static let prunedNames: Set<String> = [".git", "node_modules", "Pods", "DerivedData"]

    /// The names the searches look for.
    static let searchedNames: Set<String> = [".build", "build", "target", "node_modules", "Pods"]

    /// Folders of build output and installed packages: the ones the searches
    /// look for, and Python's `.venv`, which no item lists but whose insides
    /// belong to it.
    static let buildFolderNames = searchedNames.union([".venv"])

    init(
        roots: [String],
        homeReal: String,
        claimed: Set<String>? = nil,
        outermostBuildFolders: Bool = true,
        walker: any FolderWalking = FolderTree(),
        timeLimit: Duration? = nil,
        guarded: (@Sendable (GuardedFolder) -> Void)? = nil,
    ) {
        self.roots = roots
        self.claimed = claimed
        self.library = "\(homeReal)/Library"
        self.pruned = outermostBuildFolders ? Self.prunedNames.union(Self.buildFolderNames) : Self.prunedNames
        self.sharedNames = outermostBuildFolders ? Self.searchedNames.union([self.gitName]) : []
        self.tellsWorktrees = outermostBuildFolders
        self.timeLimit = timeLimit
        self.walker = walker
        self.guarded = guarded
    }

    /// The folders called `name`, in the order the walk finds them, each as
    /// soon as it's found. What the walk found stays for a caller after it
    /// ends. The walk stops once every caller has stopped listening; a
    /// caller after that starts it again.
    func folders(named name: String) -> AsyncStream<String> {
        if let search = self.searches[name], let folders = search.found.folders(named: name, cancelling: search.walk) {
            return folders
        }
        let names = self.sharedNames.contains(name) ? self.sharedNames : [name]
        let found = FoundFolders()
        let walk = Task {
            await self.walk(names: names) { name, folder in
                found.append(folder, named: name)
            }
            found.finish()
        }
        for name in names {
            self.searches[name] = (found, walk)
        }
        // A walk no one has joined yet can't have stopped.
        return self.folders(named: name)
    }

    /// Every `.git` the walk passes, whether a folder, a file or a symlink,
    /// handed over as `folders(named:)` hands over folders.
    func gits() -> AsyncStream<String> {
        self.folders(named: self.gitName)
    }

    /// Off the actor, so a long walk keeps neither the walks for other
    /// names nor the callers waiting. Each root's walk runs on a thread of
    /// its own, and once the time limit passes the search goes on to the
    /// next root without it. Not private, so the tests can check the walk
    /// for every name against each name's own.
    @concurrent
    nonisolated func walk(names: Set<String>, found: @escaping @Sendable (_ name: String, _ folder: String) -> Void)
        async
    {
        for root in self.roots where !Task.isCancelled {
            let walk = DetachedWalk(root)
            walk.start(with: self.walker) { entry in
                self.visit(entry, names: names, found: found)
            }
            if let folder = await walk.wait(within: self.timeLimit) {
                self.miss(.waited(folder))
            }
        }
    }

    private nonisolated func visit(
        _ entry: FileTree.Entry,
        names: Set<String>,
        found: (_ name: String, _ folder: String) -> Void,
    ) -> FileTree.Decision {
        // A folder comes again once its insides are done.
        if entry.kind == .directoryPost {
            return .proceed
        }
        if entry.path.bytesEqual(self.library) {
            return .skipChildren
        }
        if let claimed, entry.kind != .other {
            // A worktree called `build` isn't a build folder.
            if entry.level == 0, entry.kind == .directory {
                return .proceed
            }
            if claimed.contains(entry.path) {
                return .skipChildren
            }
        }
        if let decision = self.decision(onWorktree: entry) {
            return decision
        }
        if let claimed, entry.kind != .other {
            // A build folder around one would count it again.
            if names.contains(entry.name), claimed.contains(where: { $0.hasBytePrefix("\(entry.path)/") }) {
                return .skipChildren
            }
        }
        if names.contains(entry.name),
           entry.kind == .directory || entry.kind == .unreadable || entry.name == self.gitName
        {
            found(entry.name, entry.path)
            return .skipChildren
        }
        self.missUnreadable(entry)
        return self.pruned.contains(entry.name) ? .skipChildren : .proceed
    }

    /// What to do with a folder called like a build folder that is a linked
    /// worktree, or can't be told from one; nil for any other.
    private nonisolated func decision(onWorktree entry: FileTree.Entry) -> FileTree.Decision? {
        guard self.tellsWorktrees, entry.kind == .directory, self.pruned.contains(entry.name),
              entry.name != self.gitName
        else {
            return nil
        }

        if FileSystem.isClosedFolder(entry.path) {
            guard self.claimed != nil else {
                return nil
            }

            self.miss(.closed(entry.path))
            return .skipChildren
        }
        switch RepositoryFolder(path: entry.path).isLinkedWorktree {
        case true?:
            return .proceed
        case false?:
            return nil
        case nil:
            self.miss(.unreadGit(entry.path))
            return .skipChildren
        }
    }

    /// Notes a folder the walk couldn't read. In the project folders, as the
    /// script's `find`, only one macOS guards. A closed worktree itself is
    /// said by `WorktreeSearch`.
    private nonisolated func missUnreadable(_ entry: FileTree.Entry) {
        if entry.kind == .unreadable, entry.error == .notPermitted {
            self.miss(.refused(entry.path))
            return
        }
        guard self.claimed != nil, entry.level > 0, entry.error != .noSuchFileOrDirectory else {
            return
        }

        if entry.kind == .unreadable {
            self.miss(.closed(entry.path))
        } else if entry.kind == .error, entry.error != nil {
            // What can't be looked at is in a closed folder.
            self.miss(.closed(FileSystem.dirname(entry.path)))
        }
    }

    /// Says so once, whatever the walk comes to in the folder.
    private nonisolated func miss(_ folder: GuardedFolder) {
        if self.missedFolders.withLock({ $0.insert(folder).inserted }) {
            self.guarded?(folder)
        }
    }

    /// Whether something kept the walk from a folder, so there may be more than
    /// it found. Settled once `folders(named:)` has handed over the last one.
    nonisolated var hasMissedFolders: Bool {
        self.missedFolders.withLock { !$0.isEmpty }
    }
}

extension ProjectSearch {
    /// A scan's search through `roots`, as its config asks.
    init(
        roots: [String],
        claimed: Set<String>? = nil,
        config: ScanConfig,
        policy: PathPolicy,
        walker: any FolderWalking,
        warn: @escaping @Sendable (String) -> Void,
    ) {
        let guarded: (@Sendable (GuardedFolder) -> Void)? = if config.explainsGuardedFolders {
            { warn($0.warning(policy: policy)) }
        } else {
            nil
        }
        self.init(
            roots: roots,
            homeReal: policy.homeReal,
            claimed: claimed,
            outermostBuildFolders: config.outermostBuildFolders,
            walker: walker,
            timeLimit: config.projectSearchTimeLimit,
            guarded: guarded,
        )
    }
}
