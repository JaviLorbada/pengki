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

    public init(
        kilobytes: Int64,
        isRepository: Bool = false,
        repositories: [String] = [],
        isArchive: Bool = false,
        archives: [String] = [],
        isComplete: Bool = true,
        programs: [String] = [],
    ) {
        self.kilobytes = kilobytes
        self.isRepository = isRepository
        self.repositories = repositories
        self.isArchive = isArchive
        self.archives = archives
        self.isComplete = isComplete
        self.programs = programs
    }
}
