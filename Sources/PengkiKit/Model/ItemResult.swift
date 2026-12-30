public import Foundation

/// What one item found: the folders it would delete and how much space they take.
public struct ItemResult: Sendable, Identifiable, Codable, Equatable {
    public var item: Item
    /// Resolved paths, sorted and without duplicates. Each one passed the path
    /// policy when it was listed. Empty for Homebrew, which brew cleans itself.
    public var paths: [String]
    /// Size as the report prints it: the sum of `du -sk` over `paths`, or for
    /// Homebrew what `brew cleanup` says it would free.
    public var kilobytes: Int64
    /// Where the item looks, as the dim line under its row says it.
    public var location: String
    /// The DerivedData breakdown, only for `.derivedData`.
    public var derivedData: DerivedDataBreakdown?
    /// False when a folder, or a project folder searched for them, could not
    /// be read, so the size is a lower bound.
    public var sizeKnown: Bool
    /// Each folder's size, by path, when the item measured them one by one.
    public var folderKilobytes: [String: Int64]?
    /// Build folders kept because each holds a git repository, in path
    /// order: left out of `paths`, or among them when the scan lists them
    /// (`ScanConfig.listsKeptFolders`). Nil for items that never keep a
    /// folder, and in scans saved before.
    public var kept: [KeptFolder]?
    /// What a custom DerivedData location holds that Xcode didn't clearly
    /// make, never among `paths`. Nil for anything else, and in scans saved
    /// before.
    public internal(set) var unrecognized: [UnrecognizedFolder]?
    /// What the git worktree is called that each folder found outside the
    /// project folders is in, by the folder's path. Such a folder joins `paths`
    /// a `QuietTime` after its last change, and a clean asks again. Nil when
    /// the scan went through no such worktree, and in scans saved before.
    public internal(set) var worktrees: [String: String]?
    /// Build folders only someone's pick cleans: such a one that changed since,
    /// and any that holds an Xcode archive. In path order, never among `paths`.
    /// Nil when the scan doesn't list them (`ScanConfig.listsKeptFolders`), for
    /// other items, and in scans saved before.
    public internal(set) var uncounted: [UncountedFolder]?
    /// When anything in its folders last changed. Nil for Homebrew, which
    /// has no folders, and in scans saved before.
    public internal(set) var lastModified: Date?
    /// When each folder last changed, by path, when the item measured them
    /// one by one.
    public internal(set) var folderLastModified: [String: Date]?

    public var id: Item {
        self.item
    }

    public var bytes: Int64 {
        self.kilobytes * 1024
    }

    public var label: String {
        self.item.label(count: self.paths.count)
    }

    /// Items with nothing to reclaim are listed as "none" and never cleaned.
    public var isEmpty: Bool {
        self.kilobytes <= 0
    }

    public init(
        item: Item,
        paths: [String],
        kilobytes: Int64,
        location: String,
        derivedData: DerivedDataBreakdown? = nil,
        sizeKnown: Bool = true,
        folderKilobytes: [String: Int64]? = nil,
        kept: [KeptFolder]? = nil,
        unrecognized: [UnrecognizedFolder]? = nil,
        worktrees: [String: String]? = nil,
        uncounted: [UncountedFolder]? = nil,
        lastModified: Date? = nil,
        folderLastModified: [String: Date]? = nil,
    ) {
        self.item = item
        self.paths = paths
        self.kilobytes = kilobytes
        self.location = location
        self.derivedData = derivedData
        self.sizeKnown = sizeKnown
        self.folderKilobytes = folderKilobytes
        self.kept = kept
        self.unrecognized = unrecognized
        self.worktrees = worktrees
        self.uncounted = uncounted
        self.lastModified = lastModified
        self.folderLastModified = folderLastModified
    }
}

/// What DerivedData holds: the caches every project shares, and one folder per project.
public struct DerivedDataBreakdown: Sendable, Equatable, Codable {
    public var compilationCacheKilobytes: Int64
    public var moduleCacheKilobytes: Int64
    public var otherKilobytes: Int64
    /// What each folder among the rest takes, by path. Loose files and links,
    /// which only a clean of the whole folder takes, count in `otherKilobytes`
    /// alone. Nil in scans saved before.
    public internal(set) var otherFolders: [String: Int64]?
    /// Largest first, ties in the order `sort` leaves them.
    public var projects: [DerivedDataProject]

    public init(
        compilationCacheKilobytes: Int64 = 0,
        moduleCacheKilobytes: Int64 = 0,
        otherKilobytes: Int64 = 0,
        otherFolders: [String: Int64]? = nil,
        projects: [DerivedDataProject] = [],
    ) {
        self.compilationCacheKilobytes = compilationCacheKilobytes
        self.moduleCacheKilobytes = moduleCacheKilobytes
        self.otherKilobytes = otherKilobytes
        self.otherFolders = otherFolders
        self.projects = projects
    }

    public var totalKilobytes: Int64 {
        self.compilationCacheKilobytes + self.moduleCacheKilobytes + self.otherKilobytes
            + self.projects.reduce(0) { $0 + $1.kilobytes }
    }
}

public struct DerivedDataProject: Sendable, Equatable, Identifiable, Codable {
    public enum Status: Sendable, Equatable, Codable {
        /// Last built on this day, `YYYY-MM-DD`.
        case built(String)
        /// The workspace it was built from no longer exists.
        case gone
    }

    /// `Folder/Project`, from the workspace path.
    public var name: String
    public var status: Status
    public var kilobytes: Int64
    /// The project's folder inside DerivedData.
    public var folder: String
    public var workspacePath: String
    /// When anything in its folder last changed; nil in scans saved before.
    public let lastModified: Date?

    public var id: String {
        self.folder
    }

    public init(
        name: String,
        status: Status,
        kilobytes: Int64,
        folder: String,
        workspacePath: String,
        lastModified: Date? = nil,
    ) {
        self.name = name
        self.status = status
        self.kilobytes = kilobytes
        self.folder = folder
        self.workspacePath = workspacePath
        self.lastModified = lastModified
    }

    public var statusText: String {
        switch self.status {
        case let .built(day):
            "built \(day)"
        case .gone:
            "project gone"
        }
    }
}
