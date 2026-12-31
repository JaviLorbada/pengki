/// What only a git worktree holds, read right before it is removed. What is
/// made again, such as build output, isn't in it.
public struct WorktreeLoss: Sendable, Equatable {
    /// The files changed or not tracked, a new folder as one with a trailing
    /// slash; nil when git couldn't tell.
    public let changedFiles: [String]?
    /// Each file not tracked, when `changedFiles` has a new folder; empty when
    /// it has none, and nil when git couldn't tell.
    public let newFiles: [String]?
    /// The files git ignores, a folder with a trailing slash; nil when git
    /// couldn't tell.
    public let ignoredFiles: [String]?
    /// How many commits no branch holds; nil when git couldn't tell.
    public let commits: Int?
    /// The Xcode archives in what git ignores, by their paths in it.
    public let archives: [String]
    /// The git repositories there, and those around files git tracks, other
    /// than the clones of packages.
    public let repositories: [String]
    /// Whether Pengki looked all through it for those.
    public let sawAll: Bool
    /// Whether git keeps submodules for it, with any commits made in them.
    public let hasSubmodules: Bool
    /// Why it is locked, empty when nobody said; nil when it isn't.
    public let lock: String?
    /// Where other disks are mounted in it, `build/mnt`: nobody can accept to
    /// lose what is on those. Nil when macOS couldn't tell.
    public let mountedDisks: [String]?

    public init(
        changedFiles: [String]? = [],
        newFiles: [String]? = [],
        ignoredFiles: [String]? = [],
        commits: Int? = 0,
        archives: [String] = [],
        repositories: [String] = [],
        sawAll: Bool = true,
        hasSubmodules: Bool = false,
        lock: String? = nil,
        mountedDisks: [String]? = [],
    ) {
        self.changedFiles = changedFiles
        self.newFiles = newFiles
        self.ignoredFiles = ignoredFiles
        self.commits = commits
        self.archives = archives
        self.repositories = repositories
        self.sawAll = sawAll
        self.hasSubmodules = hasSubmodules
        self.lock = lock
        self.mountedDisks = mountedDisks
    }

    public var isNothing: Bool {
        self == WorktreeLoss()
    }

    /// Whether someone told of `known` knows of all this too. What git
    /// couldn't say then, and can now, is news. Another disk mounted in it is
    /// never covered: emptying the Trash would delete that disk's files.
    func isCovered(by known: WorktreeLoss) -> Bool {
        self.isCovered(self.changedFiles, by: known.changedFiles)
            && self.isCovered(self.newFiles, by: known.newFiles)
            && self.isCovered(self.ignoredFiles, by: known.ignoredFiles)
            && self.commits.map { $0 <= known.commits ?? 0 } ?? (known.commits == nil)
            && self.isCovered(self.archives, by: known.archives)
            && self.isCovered(self.repositories, by: known.repositories)
            && (self.sawAll || !known.sawAll)
            && (!self.hasSubmodules || known.hasSubmodules)
            && (self.lock == nil || self.lock == known.lock)
            && self.mountedDisks == []
    }

    private func isCovered(_ files: [String]?, by known: [String]?) -> Bool {
        files.map { Set($0).isSubset(of: known ?? []) } ?? (known == nil)
    }
}
