/// Everything a scan needs to know besides the tools it runs.
public struct ScanConfig: Sendable {
    /// `$HOME` exactly as given. Paths are shortened to `~` against this string,
    /// and checked against its resolved form.
    public var home: String
    /// Folders to search for build folders, as given: `~` is expanded later.
    public var projectDirectories: [String]
    /// Folders to look for installed Xcodes in.
    public var applicationsDirectories: [String]
    /// Every account's Library, to look for what else is big in.
    public var libraryDirectory = "/Library"
    /// The smallest of what else is big: 1 GB as Finder counts it.
    public var largeThingKilobytes: Int64 = 976_563
    public var skipped: Set<Item>
    /// Runtimes unused for this many days get flagged.
    public var staleDays: Int
    /// Whether to list installed Xcodes and simulator runtimes after the items.
    public var includeExtras: Bool
    /// Whether to list what Android Studio keeps. Only the app asks for it;
    /// the command line's report has no such section.
    public var includeAndroid: Bool
    /// Whether to list what coding agents and AI tools keep. Only the app
    /// asks for it; the command line's report has no such section.
    public var includeAgents = false
    /// Whether to list the git worktrees of repositories in the project
    /// folders after the extras. Run under the original script's name the tool
    /// runs no git for them, so its report and tool calls stay the script's.
    public var includeWorktrees: Bool
    /// Whether to list every simulator with the extras, in each of simctl's
    /// device sets. Only the app asks for it; the command line's report has
    /// no such section.
    public var includeSimulators: Bool
    /// Whether a project search keeps out of every build folder but the one
    /// it looks for, so a folder inside another counts only as part of the
    /// outer one. Run under the original script's name the searches are the
    /// script's `find`, which looks inside them.
    public var outermostBuildFolders: Bool
    /// Whether build folders are also looked for in the git worktrees outside
    /// the project folders, of the repositories in them. One there waits a
    /// `QuietTime` after its last change. Run under the original script's name
    /// the project folders are all it searches.
    public var searchesWorktrees: Bool
    /// Whether a build folder that holds a git repository or an Xcode archive,
    /// or a package cache with a git worktree's commits, is kept, with a
    /// warning, and a clean asks about each again. Run under the original
    /// script's name the folders are the script's, which lists them and asks
    /// git once.
    public var keepsFoldersWithRepositories: Bool
    /// Whether one with a repository is listed with the item's, flagged in its
    /// `kept`, rather than left out with a warning: the app counts it, and
    /// warns at its row. And whether one with an Xcode archive, or in a
    /// worktree and changed too recently, is in the item's `uncounted`, rather
    /// than only in a warning.
    public var listsKeptFolders = false
    /// Whether a clean tries each folder that couldn't go once more, after
    /// the item's others. Run under the original script's name it doesn't,
    /// as the script's `rm -rf` doesn't.
    public var retriesFailedRemovals: Bool
    /// Whether a clean's warning about a folder that couldn't go says why,
    /// when the system said. Run under the original script's name it
    /// doesn't, as the script's doesn't.
    public var explainsFailedRemovals: Bool
    /// How long a scan waits for Homebrew's dry run before it stops brew and
    /// leaves Homebrew unmeasured. Nil waits as long as brew takes, as the
    /// script does under its name; as `pengki` it waits a minute, since the
    /// dry run takes 2 to 7 seconds and a big Cellar on a slow disk longer.
    public var homebrewTimeLimit: Duration?
    /// How long the project search waits on one project folder before it
    /// leaves the rest of it out. Nil waits as long as the disk takes, as
    /// the script does under its name; as `pengki` it waits a minute, since
    /// the walk takes seconds even through tens of thousands of folders.
    public var projectSearchTimeLimit: Duration?
    /// Whether the project search warns about a folder macOS kept it from,
    /// refusing it or still waiting when the time limit passed, and says
    /// where to allow access. Run under the original script's name it
    /// doesn't, as the script's `find`, whose errors go nowhere, doesn't.
    public var explainsGuardedFolders: Bool
    /// Whether a custom DerivedData location keeps what Xcode didn't clearly
    /// make there, with a warning. Run under the original script's name the
    /// whole folder goes, as the script removes it.
    public var keepsOthersInCustomDerivedData: Bool
    /// Whether a folder with another disk mounted in it is kept, with a
    /// warning. Run under the original script's name it goes, and what is on
    /// the disk with it, as the script's `rm -rf` removes it.
    public var keepsFoldersWithDisks: Bool
    /// The environment the scan runs in. Git's variables, such as `GIT_DIR`,
    /// come from here.
    public var environment: [String: String]

    public init(
        home: String,
        projectDirectories: [String],
        applicationsDirectories: [String],
        skipped: Set<Item> = [],
        staleDays: Int = 90,
        includeExtras: Bool = true,
        includeAndroid: Bool = false,
        includeWorktrees: Bool = false,
        includeSimulators: Bool = false,
        outermostBuildFolders: Bool = true,
        searchesWorktrees: Bool = true,
        keepsFoldersWithRepositories: Bool = true,
        retriesFailedRemovals: Bool = true,
        explainsFailedRemovals: Bool = true,
        homebrewTimeLimit: Duration? = nil,
        projectSearchTimeLimit: Duration? = nil,
        explainsGuardedFolders: Bool = true,
        keepsOthersInCustomDerivedData: Bool = true,
        keepsFoldersWithDisks: Bool = true,
        environment: [String: String] = [:],
    ) {
        self.home = home
        self.projectDirectories = projectDirectories
        self.applicationsDirectories = applicationsDirectories
        self.skipped = skipped
        self.staleDays = staleDays
        self.includeExtras = includeExtras
        self.includeAndroid = includeAndroid
        self.includeWorktrees = includeWorktrees
        self.includeSimulators = includeSimulators
        self.outermostBuildFolders = outermostBuildFolders
        self.searchesWorktrees = searchesWorktrees
        self.keepsFoldersWithRepositories = keepsFoldersWithRepositories
        self.retriesFailedRemovals = retriesFailedRemovals
        self.explainsFailedRemovals = explainsFailedRemovals
        self.homebrewTimeLimit = homebrewTimeLimit
        self.projectSearchTimeLimit = projectSearchTimeLimit
        self.explainsGuardedFolders = explainsGuardedFolders
        self.keepsOthersInCustomDerivedData = keepsOthersInCustomDerivedData
        self.keepsFoldersWithDisks = keepsFoldersWithDisks
        self.environment = environment
    }

    /// The configuration the bash script derives from its environment:
    /// `HOME`, `<PREFIX>_PROJECT_DIRS` and `<PREFIX>_APPLICATIONS_DIRS`, the prefix being the command name's, with
    /// `--projects` taking precedence. Empty variables count as unset. The
    /// items the command doesn't know are skipped too.
    public static func fromEnvironment(
        _ environment: [String: String],
        projects: String? = nil,
        skipped: Set<Item> = [],
        includeExtras: Bool = true,
        command: CommandName = .product,
    ) -> ScanConfig {
        let home = environment["HOME"] ?? ""
        let projectList = projects
            ?? command.value("PROJECT_DIRS", in: environment)
            ?? self.defaultProjectDirectories(home: home)
        let applicationsList = command.value("APPLICATIONS_DIRS", in: environment)
            ?? "/Applications:\(home)/Applications"
        var config = ScanConfig(
            home: home,
            projectDirectories: self.splitList(projectList),
            applicationsDirectories: self.splitList(applicationsList),
            skipped: skipped.union(Set(Item.allCases).subtracting(Item.known(by: command))),
            includeExtras: includeExtras,
            includeWorktrees: includeExtras && command == .product,
            outermostBuildFolders: command == .product,
            searchesWorktrees: command == .product,
            keepsFoldersWithRepositories: command == .product,
            retriesFailedRemovals: command == .product,
            explainsFailedRemovals: command == .product,
            homebrewTimeLimit: command == .product ? .seconds(60) : nil,
            projectSearchTimeLimit: command == .product ? .seconds(60) : nil,
            explainsGuardedFolders: command == .product,
            keepsOthersInCustomDerivedData: command == .product,
            keepsFoldersWithDisks: command == .product,
            environment: environment,
        )
        config.libraryDirectory = command.value("LIBRARY_DIR", in: environment) ?? config.libraryDirectory
        return config
    }

    public static func defaultProjectDirectories(home: String) -> String {
        ["Developer", "Development", "dev", "Documents/Workspace", "Projects"]
            .map { "\(home)/\($0)" }
            .joined(separator: ":")
    }

    /// Splits a colon-separated list the way the script reads it, one entry per
    /// line after `tr ':' '\n'`, dropping empty entries.
    public static func splitList(_ list: String) -> [String] {
        list.split(omittingEmptySubsequences: true) { $0 == ":" || $0 == "\n" }.map(String.init)
    }

    /// Parses `--skip`: whitespace is ignored, so "a, b" and "a,b" mean the same.
    /// Throws for the first id that isn't an item `command` knows.
    public static func parseSkip(_ value: String, command: CommandName = .product) throws(PreflightError) -> Set<Item> {
        let compact = String(value.unicodeScalars.filter { !" \t\n\u{0B}\u{0C}\r".unicodeScalars.contains($0) })
        var items = Set<Item>()
        for id in compact.split(separator: ",", omittingEmptySubsequences: true) {
            guard let item = Item(rawValue: String(id)), Item.known(by: command).contains(item) else {
                throw .unknownItem(String(id))
            }

            items.insert(item)
        }
        return items
    }

    /// True when the items Xcode or Simulator may be using are all skipped.
    public var skipsEverythingXcodeUses: Bool {
        Item.allCases.filter(\.needsXcodeClosed).allSatisfy(self.skipped.contains)
    }
}
