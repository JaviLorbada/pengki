/// What would go with one big thing, for the question about it to say.
public struct LargeThingContents: Sendable, Equatable {
    /// All of it, also what the list leaves out of its size, as Pengki lists
    /// it elsewhere; at least this much when it isn't `complete`.
    public let kilobytes: Int64
    /// Whether it is a git repository itself.
    public let isRepository: Bool
    /// The git repositories inside it, by their paths below it, sorted.
    public let repositories: [String]
    /// Whether it is an Xcode archive itself, or in one.
    public let isArchive: Bool
    /// The Xcode archives inside it, by their paths below it, sorted: each
    /// may be the only copy of a build that shipped.
    public let archives: [String]
    /// Whether Pengki looked all through it. When it couldn't, there may be a
    /// repository or an archive it didn't see.
    public let isComplete: Bool
    /// The programs that have it or something in it open, or run from it, sorted.
    public internal(set) var programs: [String]
    /// The cloud that keeps it too, such as "iCloud" or "Dropbox": it goes
    /// from there as well. Nil for one only on this Mac.
    public internal(set) var cloud: String?

    public init(
        kilobytes: Int64,
        isRepository: Bool = false,
        repositories: [String] = [],
        isArchive: Bool = false,
        archives: [String] = [],
        isComplete: Bool = true,
        programs: [String] = [],
        cloud: String? = nil,
    ) {
        self.kilobytes = kilobytes
        self.isRepository = isRepository
        self.repositories = repositories
        self.isArchive = isArchive
        self.archives = archives
        self.isComplete = isComplete
        self.programs = programs
        self.cloud = cloud
    }

    /// How much of it Pengki could measure; nil when that is none of it, never
    /// zero for that.
    public var measuredKilobytes: Int64? {
        self.kilobytes == 0 && !self.isComplete ? nil : self.kilobytes
    }

    /// Whether this has something the question didn't say, when it said `told`.
    func hasNews(since told: LargeThingContents) -> Bool {
        // An app writes to its data all the time: only a size the question got wrong is news.
        self.kilobytes > told.kilobytes + max(told.kilobytes / 10, 100_000)
            || (self.isRepository && !told.isRepository)
            || (self.isArchive && !told.isArchive)
            || (told.isComplete && !self.isComplete)
            || !Set(self.repositories).isSubset(of: told.repositories)
            || !Set(self.archives).isSubset(of: told.archives)
            || !Set(self.programs).isSubset(of: told.programs)
            || (self.cloud != nil && self.cloud != told.cloud)
    }
}
