import Dispatch
import Synchronization

/// Looks for a git repository in a build folder, while a scan measures it
/// and again right before a clean takes it. A project's repository ignores
/// its build folders, so it can't see the edits or commits of a dependency
/// cloned into one: a `.git` of any kind (a folder, the file of a worktree or
/// submodule, a symlink) at any depth keeps the folder.
struct RepositorySearch: Sendable {
    /// Whether the clones SwiftPM makes while it resolves packages, and Xcode
    /// through it, don't count. Each sits in a `checkouts` folder next to the
    /// `repositories` it was cloned from, wherever the build put the pair:
    /// in `.build`, in SourceKit-LSP's `.build/index-build`, or in the
    /// `SourcePackages` of any folder Xcode builds into. Resolving the
    /// packages clones them again at the commits `Package.resolved` pins.
    let skipsPackageClones: Bool

    init(skipsPackageClones: Bool = false) {
        self.skipsPackageClones = skipsPackageClones
    }

    /// The first repository in `folder` that counts, from a walk of its own,
    /// on a GCD thread as the measurer's is. Cancelling the task doesn't stop
    /// it: half a search can't say a folder is safe to delete.
    func firstRepository(in folder: String) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var found: String?
                FileTree().walk(folder) { entry in
                    found = self.repository(at: entry, in: folder)
                    return found == nil ? .proceed : .stop
                }
                continuation.resume(returning: found)
            }
        }
    }

    /// Every repository in `folder` but the clones of its packages, for a
    /// question that names them. Someone made this folder, so only a clone
    /// `PackageClones` can vouch for is left out. Cancelling the task stops it, and it says when it couldn't read
    /// everything: either way it can't tell there are no others.
    func find(in folder: String) async -> RepositoryFinding {
        let stop = Mutex(false)
        let packages = PackageClones(folder: folder)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    var found: [String] = []
                    var sawAll = true
                    var finished = false
                    FileTree().walk(folder) { entry in
                        if stop.withLock({ $0 }) {
                            sawAll = false
                            return .stop
                        }
                        if entry.kind == .unreadable || entry.kind == .error {
                            sawAll = false
                        }
                        // The folder itself comes again last, unless the walk
                        // couldn't start or broke off.
                        if entry.level == 0, entry.kind == .directoryPost {
                            finished = true
                        }
                        // A folder comes again after its children.
                        if entry.kind != .directoryPost,
                           let repository = self.repository(at: entry, besides: packages)
                           ?? self.bareRepository(at: entry, besides: packages)
                        {
                            found.append(repository)
                        }
                        return .proceed
                    }
                    continuation.resume(returning: sawAll && finished ? self.finding(found, in: folder) : .unknown)
                }
            }
        } onCancel: {
            stop.withLock { $0 = true }
        }
    }

    private func finding(_ repositories: [String], in folder: String) -> RepositoryFinding {
        guard !repositories.isEmpty else {
            return .notFound
        }

        let inside = repositories.filter { !$0.bytesEqual(folder) }
        return .found(
            itself: inside.count < repositories.count,
            inside: inside
                .map { String(decoding: $0.utf8.dropFirst(folder.utf8.count + 1), as: UTF8.self) }
                .sortedBytewise(),
        )
    }

    /// The repository `entry` is the `.git` of, when it counts: the folder
    /// holding it.
    func repository(at entry: FileTree.Entry, in folder: String) -> String? {
        guard self.isNamed(".git", entry.name, at: entry.path) else {
            return nil
        }

        if self.skipsPackageClones, self.isInPackageClone(entry.path, in: folder) {
            return nil
        }
        return FileSystem.dirname(entry.path)
    }

    /// The repository `entry` is the `.git` of, unless it is a package's
    /// checkout.
    private func repository(at entry: FileTree.Entry, besides packages: PackageClones) -> String? {
        guard self.isNamed(".git", entry.name, at: entry.path), !packages.isCheckout(entry.path) else {
            return nil
        }

        return FileSystem.dirname(entry.path)
    }

    /// The bare repository `entry` is the `HEAD` of, unless it is a package's
    /// clone: a folder such as `api.git`, which has no `.git` but what one
    /// holds. A `.git`, and the submodules' folders in it, are part of the
    /// repository around it.
    private func bareRepository(at entry: FileTree.Entry, besides packages: PackageClones) -> String? {
        guard entry.kind == .other, self.isNamed("HEAD", entry.name, at: entry.path) else {
            return nil
        }

        let repository = FileSystem.dirname(entry.path)
        guard FileSystem.isDirectory("\(repository)/objects"), FileSystem.isDirectory("\(repository)/refs"),
              !self.isInGit(repository, in: packages.folder), !packages.isClone(repository)
        else {
            return nil
        }

        return repository
    }

    /// Whether `path` is a `.git` inside `folder`, or in one.
    private func isInGit(_ path: String, in folder: String) -> Bool {
        var current = path
        while current.hasBytePrefix("\(folder)/") {
            if self.isNamed(".git", FileSystem.basename(current), at: current) {
                return true
            }
            current = FileSystem.dirname(current)
        }
        return false
    }

    /// Whether git finds what is at `path`, called `own`, by `name`: most
    /// disks ignore the case of its letters, so the disk is asked when only
    /// that differs. On one that doesn't, `name` may be something else.
    private func isNamed(_ name: String, _ own: String, at path: String) -> Bool {
        guard own.utf8.count == name.utf8.count else {
            return false
        }

        if own == name {
            return true
        }
        guard own.lowercased() == name.lowercased(), let itself = FileID(path) else {
            return false
        }

        return itself == FileID("\(FileSystem.dirname(path))/\(name)")
    }

    /// Whether `path`, below its repository's folder, sits in a `checkouts`
    /// folder inside `folder` that has `repositories` next to it.
    private func isInPackageClone(_ path: String, in folder: String) -> Bool {
        var current = FileSystem.dirname(FileSystem.dirname(path))
        while current.hasBytePrefix("\(folder)/") {
            let parent = FileSystem.dirname(current)
            if FileSystem.basename(current).bytesEqual("checkouts"),
               FileSystem.isDirectory("\(parent)/repositories")
            {
                return true
            }
            current = parent
        }
        return false
    }
}
