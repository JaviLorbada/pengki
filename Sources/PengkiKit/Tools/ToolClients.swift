import CoreServices
public import Foundation

/// `xcrun simctl`, the only way Pengki touches simulators. Cancelling the
/// task ends a listing, and everything it started; a delete or an erase
/// is never stopped halfway.
public protocol SimctlClient: Sendable {
    /// Whether `xcrun` is installed.
    var isAvailable: Bool { get }
    /// `simctl list devices unavailable`, empty when it fails.
    func unavailableDevicesListing() async -> String
    /// `simctl runtime list -j`, nil when it fails.
    func runtimesJSON() async -> Data?
    /// `simctl list devices -j` for one device set, nil when it fails.
    func devicesJSON(in set: Simulator.DeviceSet) async -> Data?
    /// `simctl delete unavailable`.
    func deleteUnavailable() async -> Bool
    /// `simctl runtime delete <id>`.
    func deleteRuntime(_ id: String) async -> Bool
    /// `simctl delete <UDID>` or `simctl erase <UDID>` in one device set.
    func perform(_ action: Simulator.Action, on udid: UUID, in set: Simulator.DeviceSet) async -> Bool
}

/// `brew`, which measures and deletes its own leftovers.
public protocol BrewClient: Sendable {
    var isAvailable: Bool { get }
    /// What `brew cleanup --prune=all --dry-run` prints. Cancelling the task
    /// ends brew and everything it started.
    func cleanupDryRun() async -> String
    /// `brew cleanup --prune=all`, output discarded. Never stopped halfway.
    func cleanup() async -> Bool
}

/// `defaults read com.apple.dt.Xcode IDECustomDerivedDataLocation`, which
/// cancelling the task ends.
public protocol XcodeDefaultsReading: Sendable {
    /// The custom DerivedData location, empty when none is set.
    func customDerivedDataLocation() async -> String
}

/// `xcode-select -p`, which cancelling the task ends.
public protocol XcodeSelectReading: Sendable {
    /// The selected developer folder, empty when it can't tell.
    func selectedDeveloperDirectory() async -> String
}

/// `git`, asked whether it tracks anything in a folder, and about the
/// worktrees of a repository. About those it runs without the variables that
/// name another one, such as `GIT_DIR`: each is about the folder it is given.
/// Cancelling the task ends a question, and everything git started; removing
/// a worktree is never stopped halfway.
public protocol GitClient: Sendable {
    /// What `git ls-files` prints for `name` in the absolute path
    /// `directory`, whatever letter case git records either in; nil when git
    /// fails. Git runs without the environment variables in `variables`.
    func trackedFiles(in directory: String, named name: String, ignoring variables: [String]) async -> String?
    /// What `git -C directory worktree list --porcelain -z` prints, or a git
    /// too old for `-z` without it; nil when git fails.
    func worktreeList(in directory: String) async -> String?
    /// What `git -C directory status --porcelain -z --ignored=matching`
    /// prints, an entry for each changed or untracked file and each path
    /// git ignores; nil when git fails. Untracked files are listed even when
    /// git's settings hide them.
    func status(in directory: String) async -> String?
    /// Each file not tracked nor ignored, ended by a NUL, also those in the
    /// new folders `status` names whole; nil when git fails.
    func newFiles(in directory: String) async -> String?
    /// The branches and remote branches that contain HEAD, one per line; nil
    /// when git fails.
    func refsContainingHead(in directory: String) async -> String?
    /// How many commits HEAD has that no branch and no remote branch holds;
    /// nil when git fails.
    func commitsOnNoBranch(in directory: String) async -> Int?
    /// The commit `name` is at, such as HEAD or `refs/heads/main`; nil when
    /// there is none, or git fails.
    func commit(_ name: String, in directory: String) async -> String?
    /// When HEAD was committed, as `git log -1 --format=%ct` prints it; nil
    /// when git fails.
    func headCommitTime(in directory: String) async -> String?
    /// `git -C repository worktree remove path`, never forced: git refuses a
    /// worktree with changes, and keeps its branch. It deletes the files git
    /// ignores. Untracked files count as changes even when git's settings
    /// hide them, which would let git delete them.
    func removeWorktree(_ path: String, from repository: String) async -> Bool
    /// Makes one change around a worktree's way to the Trash or back. Whether
    /// git made it.
    func make(_ change: GitWorktreeChange) async -> Bool
}

/// Whether Xcode or Simulator is running.
public protocol RunningAppsChecking: Sendable {
    func isRunning(_ app: DeveloperApp) async -> Bool
}

public enum DeveloperApp: String, Sendable, CaseIterable {
    case xcode = "Xcode"
    case simulator = "Simulator"

    public var bundleIdentifier: String {
        switch self {
        case .xcode:
            "com.apple.dt.Xcode"
        case .simulator:
            "com.apple.iphonesimulator"
        }
    }
}

/// When an app was last opened, from Spotlight.
public protocol LastUsedDateReading: Sendable {
    func lastUsedDate(of path: String) -> Date?
}

// MARK: - Live implementations

public struct LiveSimctlClient: SimctlClient {
    let runner: any ProcessRunning
    /// Lets `simctl delete` print to the terminal, as the bash script let it.
    let passthroughDeletes: Bool

    public init(runner: any ProcessRunning, passthroughDeletes: Bool = false) {
        self.runner = runner
        self.passthroughDeletes = passthroughDeletes
    }

    public var isAvailable: Bool {
        self.runner.locate("xcrun") != nil
    }

    public func unavailableDevicesListing() async -> String {
        guard let output = await runner.run(
            "xcrun",
            ["simctl", "list", "devices", "unavailable"],
            stopsWhenCancelled: true,
        )
        else {
            return ""
        }

        return String(decoding: output.standardOutput, as: UTF8.self)
    }

    public func runtimesJSON() async -> Data? {
        guard let output = await runner.run("xcrun", ["simctl", "runtime", "list", "-j"], stopsWhenCancelled: true),
              output.succeeded
        else {
            return nil
        }

        return output.standardOutput
    }

    public func devicesJSON(in set: Simulator.DeviceSet) async -> Data? {
        guard let output = await self.runner.run(
                  "xcrun",
                  ["simctl"] + set.simctlArguments + ["list", "devices", "-j"],
                  stopsWhenCancelled: true,
              ),
              output.succeeded
        else {
            return nil
        }

        return output.standardOutput
    }

    public func deleteUnavailable() async -> Bool {
        await self.runner
            .run("xcrun", ["simctl", "delete", "unavailable"], passthrough: self.passthroughDeletes)?
            .succeeded ?? false
    }

    public func deleteRuntime(_ id: String) async -> Bool {
        await self.runner
            .run("xcrun", ["simctl", "runtime", "delete", id], passthrough: self.passthroughDeletes)?
            .succeeded ?? false
    }

    public func perform(_ action: Simulator.Action, on udid: UUID, in set: Simulator.DeviceSet) async -> Bool {
        await self.runner
            .run("xcrun", ["simctl"] + set.simctlArguments + [action.rawValue, udid.uuidString])?
            .succeeded ?? false
    }
}

public struct LiveBrewClient: BrewClient {
    let runner: any ProcessRunning

    public init(runner: any ProcessRunning) {
        self.runner = runner
    }

    public var isAvailable: Bool {
        self.runner.locate("brew") != nil
    }

    public func cleanupDryRun() async -> String {
        guard let output = await runner.run("brew", ["cleanup", "--prune=all", "--dry-run"], stopsWhenCancelled: true)
        else {
            return ""
        }

        return String(decoding: output.standardOutput, as: UTF8.self)
    }

    public func cleanup() async -> Bool {
        await self.runner.run("brew", ["cleanup", "--prune=all"])?.succeeded ?? false
    }
}

public struct LiveXcodeDefaults: XcodeDefaultsReading {
    let runner: any ProcessRunning

    public init(runner: any ProcessRunning) {
        self.runner = runner
    }

    public func customDerivedDataLocation() async -> String {
        await self.runner
            .run(
                "defaults",
                ["read", "com.apple.dt.Xcode", "IDECustomDerivedDataLocation"],
                stopsWhenCancelled: true,
            )?.text ?? ""
    }
}

public struct LiveXcodeSelect: XcodeSelectReading {
    let runner: any ProcessRunning

    public init(runner: any ProcessRunning) {
        self.runner = runner
    }

    public func selectedDeveloperDirectory() async -> String {
        await self.runner.run("xcode-select", ["-p"], stopsWhenCancelled: true)?.text ?? ""
    }
}

public struct LiveGitClient: GitClient {
    let runner: any ProcessRunning

    public init(runner: any ProcessRunning) {
        self.runner = runner
    }

    public func trackedFiles(
        in directory: String,
        named name: String,
        ignoring variables: [String],
    ) async -> String? {
        // The path is absolute because git ignores case only in what the
        // pathspec spells out, not in the folders above it. With
        // GIT_LITERAL_PATHSPECS set, git would look for a file called
        // ":(icase…" and find nothing, hence the first option.
        let arguments = [
            "--no-literal-pathspecs", "-C", directory, "ls-files", "--", ":(icase,literal)\(directory)/\(name)",
        ]
        return await self.text(arguments, ignoring: variables)
    }

    public func worktreeList(in directory: String) async -> String? {
        let arguments = ["-C", directory, "worktree", "list", "--porcelain"]
        let output = await self.run(arguments + ["-z"], stopsWhenCancelled: true)
        // Git before 2.36 doesn't know `-z` here, and exits with 129 for that.
        if output?.status == 129 {
            return await self.text(arguments)
        }
        return output.flatMap { $0.succeeded ? $0.text : nil }
    }

    public func status(in directory: String) async -> String? {
        await self.text([
            "-C", directory, "status", "--porcelain", "-z", "--ignored=matching", "--untracked-files=normal",
        ])
    }

    public func newFiles(in directory: String) async -> String? {
        await self.text(["-C", directory, "ls-files", "-z", "--others", "--exclude-standard"])
    }

    public func refsContainingHead(in directory: String) async -> String? {
        await self.text([
            "-C", directory, "for-each-ref", "--contains", "HEAD", "--format=%(refname)", "refs/heads", "refs/remotes",
        ])
    }

    public func commitsOnNoBranch(in directory: String) async -> Int? {
        await self
            .text(["-C", directory, "rev-list", "--count", "HEAD", "--not", "--branches", "--remotes"])
            .flatMap { Int($0) }
    }

    public func commit(_ name: String, in directory: String) async -> String? {
        await self.text(["-C", directory, "rev-parse", "--verify", "--quiet", "\(name)^{commit}"])
    }

    public func headCommitTime(in directory: String) async -> String? {
        await self.text(["-C", directory, "log", "-1", "--format=%ct"])
    }

    public func removeWorktree(_ path: String, from repository: String) async -> Bool {
        // Git looks for changes with a `git status` of its own, which takes
        // `status.showUntrackedFiles` from the settings.
        let output = await self.run(
            ["-C", repository, "-c", "status.showUntrackedFiles=normal", "worktree", "remove", path],
            stopsWhenCancelled: false,
        )
        return output?.succeeded ?? false
    }

    public func make(_ change: GitWorktreeChange) async -> Bool {
        await self.run(change.arguments, stopsWhenCancelled: false)?.succeeded ?? false
    }

    private func text(
        _ arguments: [String],
        ignoring variables: [String] = GitTracking.repositoryVariables,
    ) async -> String? {
        guard let output = await run(arguments, ignoring: variables, stopsWhenCancelled: true), output.succeeded else {
            return nil
        }

        return output.text
    }

    /// Runs git without `variables`: all that tie it to one repository, unless
    /// told otherwise.
    private func run(
        _ arguments: [String],
        ignoring variables: [String] = GitTracking.repositoryVariables,
        stopsWhenCancelled: Bool,
    ) async -> ProcessOutput? {
        guard !variables.isEmpty else {
            return await self.runner.run("git", arguments, stopsWhenCancelled: stopsWhenCancelled)
        }

        return await self.runner.run(
            "env",
            variables.flatMap { ["-u", $0] } + ["git"] + arguments,
            stopsWhenCancelled: stopsWhenCancelled,
        )
    }
}

/// Asks `pgrep -xq`, found through `PATH`, like the bash script did.
public struct PgrepRunningApps: RunningAppsChecking {
    let runner: any ProcessRunning

    public init(runner: any ProcessRunning) {
        self.runner = runner
    }

    public func isRunning(_ app: DeveloperApp) async -> Bool {
        await self.runner.run("pgrep", ["-xq", app.rawValue])?.succeeded ?? false
    }
}

public struct SpotlightLastUsedDates: LastUsedDateReading {
    public init() {}

    public func lastUsedDate(of path: String) -> Date? {
        guard let item = MDItemCreate(kCFAllocatorDefault, path as CFString),
              let value = MDItemCopyAttribute(item, kMDItemLastUsedDate)
        else {
            return nil
        }

        return value as? Date
    }
}
