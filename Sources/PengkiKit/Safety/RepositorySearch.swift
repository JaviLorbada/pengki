import Dispatch
import Foundation
import Synchronization

/// Looks for a git repository or an Xcode archive in a build folder, while a
/// scan measures it and again right before a clean takes it. A project's
/// repository ignores its build folders, so it can't see the edits or commits
/// of a dependency cloned into one: a `.git` of any kind (a folder, the file of
/// a worktree or submodule, a symlink) or a bare repository at any depth keeps
/// the folder. So does an archive, which can be the only copy of a build that
/// shipped and of its symbols.
struct RepositorySearch: Sendable {
    /// Whether the clones SwiftPM makes while it resolves packages, and Xcode
    /// through it, don't count. Each sits in a `checkouts` folder next to the
    /// `repositories` it was cloned from, wherever the build put the pair:
    /// in `.build`, in SourceKit-LSP's `.build/index-build`, or in the
    /// `SourcePackages` of any folder Xcode builds into. Resolving the
    /// packages clones them again at the commits `Package.resolved` pins, but
    /// not what someone made in one, such as a worktree, or from one, a
    /// worktree elsewhere: that counts.
    let skipsPackageClones: Bool
    /// The changes to look for too, in a folder in a worktree; nil for any
    /// other.
    let recentChanges: RecentChanges?
    /// The paths git ignores in a worktree, when only what is in them counts,
    /// and a `.git` anywhere: git has the rest.
    let ignored: [String]?

    init(skipsPackageClones: Bool = false, recentChanges: RecentChanges? = nil, ignored: [String]? = nil) {
        self.skipsPackageClones = skipsPackageClones
        self.recentChanges = recentChanges
        self.ignored = ignored
    }

    /// The search for a folder in a worktree, which looks for a change in the
    /// `QuietTime` before `now` too.
    func forWorktree(now: Date) -> RepositorySearch {
        RepositorySearch(
            skipsPackageClones: self.skipsPackageClones,
            recentChanges: RecentChanges(before: now),
            ignored: self.ignored,
        )
    }

    /// What keeps `folder`: its first recent change, where the search ends,
    /// and before it every archive and the first repository that counts, from a
    /// walk of its own, on a GCD thread as the measurer's is. Cancelling the task
    /// doesn't stop it: half a search can't say a folder is safe to delete.
    func reasonsToKeep(_ folder: String) async -> KeepReasons {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var reasons = KeepReasons()
                FileTree().walk(folder) { entry in
                    _ = reasons.note(entry, in: folder, search: self)
                    return reasons.hasChanged ? .stop : .proceed
                }
                continuation.resume(returning: reasons)
            }
        }
    }

    /// The Xcode archive `entry` is: a folder with the name Xcode gives one. A
    /// link to one isn't, since the archive stays when the link goes.
    func archive(at entry: FileTree.Entry, in folder: String) -> String? {
        guard entry.kind == .directory, entry.name.lowercased().hasSuffix(".xcarchive") else {
            return nil
        }

        return self.isIgnored(entry.path, in: folder, orHoldsIgnored: true) ? entry.path : nil
    }

    /// Whether `path` is in what git ignores, or holds some of it. By name, not
    /// by byte: git may write an accent another way than the disk does.
    private func isIgnored(_ path: String, in folder: String, orHoldsIgnored: Bool = false) -> Bool {
        guard let ignored else {
            return true
        }

        let names = path.removingPrefix("\(folder)/").pathNames
        return ignored.contains { other in
            let others = other.pathNames
            // A `.DS_Store` in what git tracks is nothing to lose.
            return names.starts(with: others)
                || orHoldsIgnored && others.last != ".DS_Store" && others.starts(with: names)
        }
    }

    /// Every repository in `folder` but the clones of its packages, for a
    /// question that names them. Someone made this folder, so only a clone
    /// `PackageClones` can vouch for is left out. Cancelling the task stops
    /// it, even in a read that never returns, and it says when it couldn't
    /// read everything: either way it can't tell there are no others.
    func find(in folder: String, walker: any FolderWalking = FileTree()) async -> RepositoryFinding {
        let packages = PackageClones(folder: folder)
        let seen = Mutex((repositories: [String](), all: true, finished: false))
        let walk = DetachedWalk(folder)
        walk.start(with: walker) { entry in
            // A folder comes again after its children.
            let repository = entry.kind == .directoryPost ? nil : self.anyRepository(at: entry, besides: packages)
            seen.withLock { seen in
                if let repository {
                    seen.repositories.append(repository)
                }
                if entry.kind == .unreadable || entry.kind == .error {
                    seen.all = false
                }
                // The folder itself comes again last, unless the walk
                // couldn't start or broke off.
                if entry.level == 0, entry.kind == .directoryPost {
                    seen.finished = true
                }
            }
            return .proceed
        }
        _ = await walk.wait(within: nil)
        guard !Task.isCancelled else {
            return .unknown
        }

        return seen.withLock { seen in
            seen.all && seen.finished ? self.finding(seen.repositories, in: folder) : .unknown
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
    /// holding it. A bare one counts too.
    func repository(at entry: FileTree.Entry, in folder: String) -> String? {
        if let bare = self.bareRepository(at: entry, besides: PackageClones(folder: folder)) {
            return self.isIgnored(bare, in: folder, orHoldsIgnored: true) ? bare : nil
        }

        guard self.isNamed(".git", entry.name, at: entry.path) else {
            return nil
        }

        if self.skipsPackageClones, PackageClones(folder: folder).isCheckout(entry.path) {
            return nil
        }
        let repository = FileSystem.dirname(entry.path)
        // Git lists no `.git`, so one around files it tracks looks like nothing.
        // The worktree's own doesn't count, and submodules have their own line.
        let isInner = !repository.bytesEqual(folder) && GitFile(entry.path)?.isLinkedWorktrees != false
        return isInner || self.isIgnored(repository, in: folder) ? repository : nil
    }

    /// The repository `entry` is the `.git` of, or the `HEAD` of when it is a
    /// bare one, unless it is a package's.
    func anyRepository(at entry: FileTree.Entry, besides packages: PackageClones) -> String? {
        self.repository(at: entry, besides: packages) ?? self.bareRepository(at: entry, besides: packages)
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
}
