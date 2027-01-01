public import Foundation
import System

/// Everything the kit reads from or does to the machine, in one value. The
/// app and the command line build the live one; tests build fakes, so no
/// test needs a stub on PATH. The path policy stays on the real disk on
/// purpose: it is the safety check, and faking it would test nothing.
public struct Dependencies: Sendable {
    /// simctl, brew, defaults, xcode-select, git, Spotlight's last-used
    /// dates, running apps and the Trash: everything that runs a process or
    /// asks the system.
    public var tools: Tools
    /// Listing, reading and removing files.
    public var files: any FileSystemAccess
    /// Walking the project folders.
    public var walker: any FolderWalking
    public var clock: any WallClock
    /// Where other disks are mounted.
    public var mounts: any MountPointsReading
    /// The home folder where deleting for good says that a development build asks.
    public var protectedHome: ProtectedHome

    public init(
        tools: Tools,
        files: any FileSystemAccess = LiveFileSystem(),
        walker: any FolderWalking = FolderTree(),
        clock: any WallClock = SystemClock(),
        mounts: any MountPointsReading = SystemMountPoints(),
        protectedHome: ProtectedHome = .current,
    ) {
        self.tools = tools
        self.files = files
        self.walker = walker
        self.clock = clock
        self.mounts = mounts
        self.protectedHome = protectedHome
    }

    /// The machine as it is, with tools found through the environment's
    /// `PATH`. Under the original script's name a removal empties a disk
    /// mounted in the folder, as the script's `rm -rf` does.
    public static func live(
        environment: [String: String],
        passthroughOutput: Bool = false,
        command: CommandName = .product,
    ) -> Dependencies {
        Dependencies(
            tools: .live(environment: environment, passthroughOutput: passthroughOutput, command: command),
            files: LiveFileSystem(emptiesMountedDisks: command == .original),
        )
    }
}

/// Listing, reading and removing files and folders.
public protocol FileSystemAccess: Sendable {
    /// What is inside a directory, and whether that is all of it.
    func listing(_ directory: String) -> FolderListing
    func isDirectory(_ path: String) -> Bool
    func isSymlink(_ path: String) -> Bool
    func exists(_ path: String) -> Bool
    /// Modification time in seconds of the path itself, 0 when it can't be read.
    func modificationTime(_ path: String) -> Int
    /// When the path itself was made, in seconds, 0 when it can't be read.
    func birthTime(_ path: String) -> Int
    func contents(of path: String) -> Data?
    /// Removes a file, or a folder and everything in it. `progress` receives
    /// the bytes removed so far, from any thread, once anything in it went, even
    /// when that freed nothing, and nil when some went that nobody counted.
    func remove(_ path: String, progress: @escaping @Sendable (Int64?) -> Void) throws
}

extension FileSystemAccess {
    /// Names inside a directory, without `.` and `..`, in no particular order:
    /// none for one that can't be listed, which `listing` tells apart.
    func childNames(_ directory: String) -> [String] {
        self.listing(directory).names
    }

    /// The names a bash glob `dir/*` expands to: no hidden names, sorted the
    /// way `LC_ALL=C` sorts them.
    func globNames(_ directory: String) -> [String] {
        self.childNames(directory).filter { !$0.hasPrefix(".") }.sortedBytewise()
    }

    /// Whether git keeps a repository in `folder`: in a `.git`, one that links
    /// to a disk that's missing too, or in the folder itself, as a bare one.
    func isRepository(_ folder: String) -> Bool {
        let git = "\(folder)/.git"
        return exists(git) || isSymlink(git)
            || ["HEAD", "objects", "refs"].allSatisfy { exists("\(folder)/\($0)") }
    }
}

/// The disk, through POSIX and FileManager.
public struct LiveFileSystem: FileSystemAccess {
    /// Whether removing a folder also empties a disk mounted in it.
    let emptiesMountedDisks: Bool

    public init(emptiesMountedDisks: Bool = false) {
        self.emptiesMountedDisks = emptiesMountedDisks
    }

    public func listing(_ directory: String) -> FolderListing { FileSystem.listing(directory) }
    public func isDirectory(_ path: String) -> Bool { FileSystem.isDirectory(path) }
    public func isSymlink(_ path: String) -> Bool { FileSystem.isSymlink(path) }
    public func exists(_ path: String) -> Bool { FileSystem.exists(path) }
    public func modificationTime(_ path: String) -> Int { FileSystem.modificationTime(path) }
    public func birthTime(_ path: String) -> Int { FileSystem.birthTime(path) }
    public func contents(of path: String) -> Data? { FileManager.default.contents(atPath: path) }
    /// Throws the fast walk's `Errno` when FileManager can't finish either:
    /// the walk's is the step that failed, where FileManager's can name another.
    public func remove(_ path: String, progress: @escaping @Sendable (Int64?) -> Void) throws {
        do throws(Errno) {
            try TreeRemover(emptiesMountedDisks: self.emptiesMountedDisks).remove(path, progress: progress)
        } catch {
            guard FileSystem.existsOrIsSymlink(path) else {
                return
            }

            // Whatever the fast walk couldn't remove, FileManager tries again.
            // It doesn't go into a mounted disk either: see removefile(3).
            // It never says what it took, so what's missing after it fails does.
            let walk = error
            let left = { Set(FileManager.default.subpaths(atPath: path) ?? []) }
            let before = left()
            do {
                try FileManager.default.removeItem(atPath: path)
                progress(nil)
            } catch {
                if !before.isSubset(of: left()) {
                    progress(nil)
                }
                throw walk
            }
        }
    }
}

/// What time it is.
public protocol WallClock: Sendable {
    func now() -> Date
}

public struct SystemClock: WallClock {
    public init() {}
    public func now() -> Date { Date() }
}

extension Tools {
    /// A machine with none of the tools: no simctl, no brew, no Xcode
    /// defaults, no git, nothing running, no Spotlight dates, and a Trash that
    /// refuses. For running the app's model in tests without any process.
    public static var unavailable: Tools {
        Tools(
            simctl: UnavailableTool(),
            brew: UnavailableTool(),
            xcodeDefaults: UnavailableTool(),
            xcodeSelect: UnavailableTool(),
            git: UnavailableTool(),
            runningApps: UnavailableTool(),
            openFiles: UnavailableTool(),
            gradleUsers: UnavailableTool(),
            emulators: UnavailableTool(),
            lastUsedDates: UnavailableTool(),
            trash: UnavailableTool(),
            freeSpace: UnavailableTool(),
        )
    }
}

private struct UnavailableTool: SimctlClient, BrewClient, XcodeDefaultsReading, XcodeSelectReading, GitClient,
    RunningAppsChecking, OpenFilesReading, GradleUsersReading, EmulatorsReading, LastUsedDateReading,
    TrashService, FreeSpaceReading
{
    struct Refused: Error {}

    var isAvailable: Bool {
        false
    }

    func unavailableDevicesListing() async -> String { "" }
    func programs(in folders: [String]) async -> [String: String] { [:] }
    func runtimesJSON() async -> Data? { nil }
    func devicesJSON(in set: Simulator.DeviceSet) async -> Data? { nil }
    func deleteUnavailable() async -> Bool { false }
    func deleteRuntime(_ id: String) async -> Bool { false }
    func perform(_ action: Simulator.Action, on udid: UUID, in set: Simulator.DeviceSet) async -> Bool { false }
    func cleanupDryRun() async -> String { "" }
    func cleanup() async -> Bool { false }
    func customDerivedDataLocation() async -> String { "" }
    func selectedDeveloperDirectory() async -> String { "" }
    func trackedFiles(in directory: String, named name: String, ignoring variables: [String]) async -> String? { nil }
    func worktreeList(in directory: String) async -> String? { nil }
    func status(in directory: String) async -> String? { nil }
    func newFiles(in directory: String) async -> String? { nil }
    func refsContainingHead(in directory: String) async -> String? { nil }
    func commitsOnNoBranch(in directory: String) async -> Int? { nil }
    func commit(_ name: String, in directory: String) async -> String? { nil }
    func headCommitTime(in directory: String) async -> String? { nil }
    func removeWorktree(_ path: String, from repository: String) async -> Bool { false }
    func make(_ change: GitWorktreeChange) async -> Bool { false }
    func isRunning(_ app: DeveloperApp) async -> Bool { false }
    func isRunning(_ user: GradleUser) async -> Bool? { false }
    func isRunning(_ name: String) async -> Bool? { false }
    func lastUsedDate(of path: String) -> Date? { nil }
    func trash(_ path: String) throws -> String { throw Refused() }
    func putBack(_ trashed: String, to original: String) throws { throw Refused() }
    func availableBytes(on path: String) async -> Int64? { nil }
}
