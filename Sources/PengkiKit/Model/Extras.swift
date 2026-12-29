public import Foundation

/// Things the report lists but the tool never deletes.
public struct Extras: Sendable, Codable, Equatable {
    public var xcodes: [InstalledXcode]
    public var runtimes: [SimulatorRuntime]
    public var worktrees: [GitWorktree]
    /// Every simulator, the largest first, when the scan lists them.
    public let simulators: [Simulator]

    public init(
        xcodes: [InstalledXcode] = [],
        runtimes: [SimulatorRuntime] = [],
        worktrees: [GitWorktree] = [],
        simulators: [Simulator] = [],
    ) {
        self.xcodes = xcodes
        self.runtimes = runtimes
        self.worktrees = worktrees
        self.simulators = simulators
    }

    /// These extras with the worktrees listed on their own instead.
    public func replacing(worktrees: [GitWorktree]) -> Extras {
        Extras(xcodes: self.xcodes, runtimes: self.runtimes, worktrees: worktrees, simulators: self.simulators)
    }

    enum CodingKeys: String, CodingKey {
        case xcodes
        case runtimes
        case worktrees
        case simulators
    }

    /// Scans saved before worktrees or simulators were listed have none.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.xcodes = try container.decode([InstalledXcode].self, forKey: .xcodes)
        self.runtimes = try container.decode([SimulatorRuntime].self, forKey: .runtimes)
        self.worktrees = try container.decodeIfPresent([GitWorktree].self, forKey: .worktrees) ?? []
        self.simulators = try container.decodeIfPresent([Simulator].self, forKey: .simulators) ?? []
    }
}

/// A linked git worktree: a second working copy of a repository, the kind
/// coding tools make for each task and leave behind. Its dependencies and
/// build output can make it large. Pengki removes one only when asked: with
/// git's own `worktree remove` when nothing in it would be lost, otherwise to
/// the Trash.
public struct GitWorktree: Sendable, Identifiable, Equatable, Codable {
    /// The worktree's folder, as git lists it.
    public var path: String
    /// The repository's main working copy, which git runs in to remove it.
    public var repository: String
    /// The branch checked out, nil when HEAD is detached.
    public var branch: String?
    public var kilobytes: Int64
    public var lastCommit: Date?
    /// Files changed or not tracked, as `git status --porcelain` lists them;
    /// nil when git couldn't tell.
    public var changes: Int?
    /// The files git ignores, which removing it would delete, leaving out
    /// build output and dependencies, such as `.build`, `dist` or
    /// `node_modules`, a Swift package's `.swiftpm` folder and Finder's
    /// `.DS_Store` files; a folder ends with a slash. Nil when git couldn't
    /// tell, or in a scan saved before Pengki looked.
    public var ignoredFiles: [String]?
    /// Whether a branch or a remote branch holds every commit in it, so that
    /// removing it loses none.
    public var commitsKept: Bool
    public var isLocked: Bool
    /// Where other disks are mounted in it, `build/mnt`: git would empty those
    /// too. Nil when macOS couldn't tell, or in a scan saved before Pengki
    /// looked.
    public private(set) var mountedDisks: [String]?
    /// The first Xcode archive in it that git ignores, `build/App.xcarchive`.
    public let archive: String?
    /// The first git repository in what git ignores of it, other than a
    /// package's clone: `node_modules/kit`.
    public let innerRepository: String?
    /// Whether Pengki looked all through it for those; nil in a scan saved
    /// before it did.
    public let sawAll: Bool?

    public init(
        path: String,
        repository: String,
        branch: String?,
        kilobytes: Int64,
        lastCommit: Date?,
        changes: Int?,
        ignoredFiles: [String]?,
        commitsKept: Bool,
        isLocked: Bool,
        mountedDisks: [String]? = [],
        archive: String? = nil,
        innerRepository: String? = nil,
        sawAll: Bool? = true,
    ) {
        self.path = path
        self.repository = repository
        self.branch = branch
        self.kilobytes = kilobytes
        self.lastCommit = lastCommit
        self.changes = changes
        self.ignoredFiles = ignoredFiles
        self.commitsKept = commitsKept
        self.isLocked = isLocked
        self.mountedDisks = mountedDisks
        self.archive = archive
        self.innerRepository = innerRepository
        self.sawAll = sawAll
    }

    public var id: String {
        self.path
    }

    /// The worktree with the disks found mounted in it since it was listed.
    public func replacing(mountedDisks: [String]?) -> GitWorktree {
        var worktree = self
        worktree.mountedDisks = mountedDisks
        return worktree
    }

    /// The worktree's folder name, or with its parent's: `fix-login/App`.
    public var name: String {
        WorktreeName(path: self.path, repository: self.repository).text
    }

    /// The repository's folder name.
    public var repositoryName: String {
        FileSystem.basename(self.repository)
    }

    /// What removing it would lose, the first of it, or nil when nothing.
    public var wouldLose: String? {
        if let first = self.mountedDisks?.first {
            return "Another disk is mounted in it, \(first)"
        }
        if self.isLocked {
            return "Locked"
        }
        if let archive {
            return "Holds an Xcode archive, \(archive)"
        }
        if let innerRepository {
            return "Holds a git repository, \(innerRepository)"
        }
        guard let changes, let ignoredFiles else {
            return "Couldn't check it for changes"
        }

        if changes == 1 {
            return "1 change not committed"
        }
        if changes > 1 {
            return "\(changes) changes not committed"
        }
        if let first = ignoredFiles.first {
            switch ignoredFiles.count {
            case 1:
                return "Holds \(first), which git ignores"
            case 2:
                return "Holds \(first) and \(ignoredFiles[1]), which git ignores"
            default:
                return "Holds \(first) and \(ignoredFiles.count - 1) more that git ignores"
            }
        }
        if !self.commitsKept {
            return "Commits on no branch"
        }
        if self.mountedDisks == nil {
            return "Couldn't check whether another disk is mounted in it"
        }
        return self.sawAll == true ? nil : "Couldn't look all through it"
    }

    /// The command that removes it when it has nothing to lose, the one Pengki
    /// runs when asked, with paths from `~/` where that reads the same.
    public func removalCommand(policy: PathPolicy) -> String {
        "git -C \(ShellWord.path(self.repository, policy: policy)) worktree remove "
            + ShellWord.path(self.path, policy: policy)
    }

    /// "kite, branch main, last commit 2026-10-21", as the report prints it.
    public var note: String {
        var note = "\(self.repositoryName), " + (self.branch.map { "branch \($0)" } ?? "detached")
        if let lastCommit {
            note += ", last commit \(DayFormat.utc(lastCommit))"
        }
        return note
    }
}

/// A word as a shell reads it: as it is when it has nothing the shell would
/// change, otherwise in single quotes.
enum ShellWord {
    static func quoted(_ word: String) -> String {
        self.isPlain(word) ? word : "'" + self.escapingQuotes(in: word) + "'"
    }

    /// By scalar, as the shell reads it: a quote that a joiner or an accent
    /// makes one character with is still a quote.
    private static func escapingQuotes(in word: String) -> String {
        word.unicodeScalars.map { $0 == "'" ? "'\\''" : String($0) }.joined()
    }

    /// Whether the shell reads `word` as it is.
    static func isPlain(_ word: some StringProtocol) -> Bool {
        !word.isEmpty && word.unicodeScalars.allSatisfy {
            CharacterSet.alphanumerics.contains($0) || "/._-+@%:,=".unicodeScalars.contains($0)
        }
    }

    /// A path as a shell command shows it: from `~/` when that reads the same,
    /// quoted when it has to be.
    static func path(_ path: String, policy: PathPolicy) -> String {
        let short = policy.tilde(path)
        if short.hasPrefix("~/"), self.isPlain(short.dropFirst(2)) {
            return short
        }
        return self.quoted(path)
    }
}

public struct InstalledXcode: Sendable, Identifiable, Equatable, Codable {
    /// The app as found, not resolved.
    public var path: String
    public var version: String
    public var build: String
    public var kilobytes: Int64
    public var lastOpened: Date?
    /// The one `xcode-select -p` points at.
    public var isSelected: Bool

    public var id: String {
        self.path
    }

    public var title: String {
        "Xcode \(self.version) (\(self.build))"
    }

    public init(path: String, version: String, build: String, kilobytes: Int64, lastOpened: Date?, isSelected: Bool) {
        self.path = path
        self.version = version
        self.build = build
        self.kilobytes = kilobytes
        self.lastOpened = lastOpened
        self.isSelected = isSelected
    }

    /// "opened 2026-10-20, selected", as the report prints it.
    public var note: String {
        var note = self.lastOpened.map { "opened \(DayFormat.utc($0))" } ?? "last opened unknown"
        if self.isSelected {
            note += ", selected"
        }
        return note
    }
}

public struct SimulatorRuntime: Sendable, Identifiable, Equatable, Codable {
    /// The id `simctl runtime delete` takes.
    public var id: String
    public var identifier: String
    public var platform: String
    public var version: String
    public var build: String
    /// What removing it frees: simctl's size, plus the download macOS keeps
    /// for it when the scan counts it.
    public var kilobytes: Int64
    /// The download macOS keeps for it, which simctl's size leaves out and
    /// `simctl runtime delete` removes with it; counted in `kilobytes`. Nil
    /// when it has none of its own, or the scan doesn't count it.
    public let downloadKilobytes: Int64?
    /// `YYYY-MM-DD`, nil when never used.
    public var lastUsedDay: String?
    /// Whole days since last use, nil when never used or the date doesn't parse.
    public var daysSinceUsed: Int?
    public var simulatorCount: Int

    public init(
        id: String,
        identifier: String,
        platform: String,
        version: String,
        build: String,
        kilobytes: Int64,
        lastUsedDay: String?,
        daysSinceUsed: Int?,
        simulatorCount: Int,
        downloadKilobytes: Int64? = nil,
    ) {
        self.id = id
        self.identifier = identifier
        self.platform = platform
        self.version = version
        self.build = build
        self.kilobytes = kilobytes
        self.downloadKilobytes = downloadKilobytes
        self.lastUsedDay = lastUsedDay
        self.daysSinceUsed = daysSinceUsed
        self.simulatorCount = simulatorCount
    }

    public var title: String {
        "\(self.platform) \(self.version) (\(self.build))"
    }

    /// The same runtime with the download macOS keeps for it counted in its size.
    func counting(downloadKilobytes download: Int64) -> SimulatorRuntime {
        SimulatorRuntime(
            id: self.id,
            identifier: self.identifier,
            platform: self.platform,
            version: self.version,
            build: self.build,
            kilobytes: self.kilobytes + download,
            lastUsedDay: self.lastUsedDay,
            daysSinceUsed: self.daysSinceUsed,
            simulatorCount: self.simulatorCount,
            downloadKilobytes: download,
        )
    }

    /// The command that removes it. Pengki shows it; it never runs it unasked.
    public var removalCommand: String {
        "xcrun simctl runtime delete \(self.id)"
    }

    /// "used 2026-10-20, 2 simulators"
    public var note: String {
        let used = self.lastUsedDay.map { "used \($0)" } ?? "never used"
        return self.simulatorCount == 1 ? "\(used), 1 simulator" : "\(used), \(self.simulatorCount) simulators"
    }

    /// Why it looks unused, or nil when it doesn't.
    public func flagReason(staleDays: Int) -> String? {
        var reason: String?
        if let days = daysSinceUsed, days >= staleDays {
            reason = "Not used in \(days) days"
        }
        if self.simulatorCount == 0 {
            reason = reason.map { "\($0), no simulators" } ?? "No simulators"
        }
        return reason
    }
}
