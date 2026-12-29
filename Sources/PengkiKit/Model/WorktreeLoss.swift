/// What only a git worktree holds, read right before it is removed. What is
/// made again, such as build output, isn't in it.
public struct WorktreeLoss: Sendable, Equatable {
    /// The files changed or not tracked; nil when git couldn't tell.
    public let changedFiles: [String]?
    /// The files git ignores, a folder with a trailing slash; nil when git
    /// couldn't tell.
    public let ignoredFiles: [String]?
    /// How many commits no branch holds; nil when git couldn't tell.
    public let commits: Int?
    /// Whether git keeps submodules for it, with any commits made in them.
    public let hasSubmodules: Bool
    /// Why it is locked, empty when nobody said; nil when it isn't.
    public let lock: String?
    /// Where other disks are mounted in it, `build/mnt`: nobody can accept to
    /// lose what is on those. Nil when macOS couldn't tell.
    public let mountedDisks: [String]?

    public init(
        changedFiles: [String]? = [],
        ignoredFiles: [String]? = [],
        commits: Int? = 0,
        hasSubmodules: Bool = false,
        lock: String? = nil,
        mountedDisks: [String]? = [],
    ) {
        self.changedFiles = changedFiles
        self.ignoredFiles = ignoredFiles
        self.commits = commits
        self.hasSubmodules = hasSubmodules
        self.lock = lock
        self.mountedDisks = mountedDisks
    }

    public var isNothing: Bool {
        self == WorktreeLoss()
    }
}
