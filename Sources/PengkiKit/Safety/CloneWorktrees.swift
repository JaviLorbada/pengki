import System

/// The git worktrees made from the clones SwiftPM and Xcode keep of packages.
/// Resolving the packages clones them again, but a worktree's commits are in
/// the clone it was made from, wherever the worktree is.
struct CloneWorktrees {
    /// Where each one is, or was, sorted: its `.git` may only have moved. When
    /// its clone doesn't say, what git keeps for it there.
    private(set) var paths: [String] = []
    /// The first clone with one.
    private(set) var clone: String?
    /// The folders that couldn't be read, so there may be more.
    private(set) var unread: [String] = []
    private let files: any FileSystemAccess

    /// Looks where the clones are in `folder`, or in a `SourcePackages` there,
    /// and nowhere else, so it takes no walk: a bare one for each package in
    /// `repositories`, and in `checkouts` a clone of that, whose submodules
    /// are in its `.git`.
    init(in folder: String, files: any FileSystemAccess = LiveFileSystem()) {
        self.files = files
        for cache in [folder, "\(folder)/SourcePackages"] {
            for name in self.names(in: "\(cache)/repositories") {
                self.look(in: "\(cache)/repositories/\(name)", of: "\(cache)/repositories/\(name)")
            }
            for name in self.names(in: "\(cache)/checkouts") {
                let checkout = "\(cache)/checkouts/\(name)"
                // A `.git` that is a file leads to a repository somewhere else.
                self.look(in: "\(checkout)/.git", of: checkout)
                self.lookForSubmodules(in: "\(checkout)/.git/modules", of: checkout)
            }
        }
        self.paths = self.paths.sortedUniqueBytewise()
    }

    /// The cache at `folder`, `kilobytes` in size, as one that is kept; nil
    /// when nothing keeps it.
    func kept(_ folder: String, kilobytes: Int64) -> KeptFolder? {
        (self.clone ?? self.unread.first).map {
            KeptFolder(
                path: folder,
                repository: $0,
                kilobytes: kilobytes,
                worktrees: self.paths,
                unread: self.unread.isEmpty ? nil : self.unread,
            )
        }
    }

    /// Why the cache at `folder` stays, as a warning; nil when it can go.
    /// Neither a worktree nor a part that couldn't be read keeps it once whoever
    /// cleans it was `told` of it.
    func reasonToKeep(_ folder: String, told: KeptFolder?, policy: PathPolicy) -> String? {
        let untold = { (found: [String], told: [String]?) in
            found.filter { path in told?.contains { $0.bytesEqual(path) } != true }
        }
        let names = untold(self.paths, told?.worktrees).map(policy.tilde)
        let start = "Skipped \(policy.tilde(folder)):"
        if let last = names.last {
            return names.count == 1
                ? "\(start) it has the commits of a git worktree, \(last)."
                : "\(start) it has the commits of \(names.count) git worktrees, "
                    + "\(names.dropLast().joined(separator: ", ")) and \(last)."
        }
        return untold(self.unread, told?.unread).isEmpty
            ? nil
            : policy.unsearched(folder)
    }

    /// Notes each worktree the repository `gitFolder` has the commits of.
    private mutating func look(in gitFolder: String, of clone: String) {
        let folder = "\(gitFolder)/worktrees"
        for name in self.names(in: folder) {
            let kept = "\(folder)/\(name)"
            // Git passes over a file, such as Finder's `.DS_Store`.
            guard FileSystem.mayBeDirectory(kept) else {
                continue
            }

            let git = GitFile("\(kept)/gitdir", key: "").map(\.gitFolder)
            self.paths.append(git.map { FileSystem.resolved(FileSystem.dirname($0)) } ?? kept)
            self.clone = self.clone ?? clone
        }
    }

    /// A submodule's repository is called after it, "Library" or
    /// "Vendor/Library", and has those of its own submodules.
    private mutating func lookForSubmodules(in folder: String, of clone: String) {
        for name in self.names(in: folder) {
            let path = "\(folder)/\(name)"
            guard FileSystem.mayBeDirectory(path), !FileSystem.isSymlink(path) else {
                continue
            }

            // "Vendor/HEAD" may be one too. In an old repository it is a link,
            // to a branch git may have packed.
            let head = "\(path)/HEAD"
            if FileSystem.isSymlink(head) || FileSystem.exists(head) && !FileSystem.isDirectory(head) {
                self.look(in: path, of: clone)
                self.lookForSubmodules(in: "\(path)/modules", of: clone)
            } else {
                self.lookForSubmodules(in: path, of: clone)
            }
        }
    }

    /// What is in `folder`; nothing when it isn't there. One that lists its
    /// names may still not say what they are. A folder that couldn't be read
    /// stands for those in it.
    private mutating func names(in folder: String) -> [String] {
        let listing = self.files.listing(folder)
        let isNoted = self.unread.contains { folder.hasBytePrefix("\($0)/") }
        if !isNoted, !listing.isWhole || FileSystem.isClosedFolder(folder) {
            self.unread.append(folder)
        }
        return listing.names.sortedBytewise()
    }
}

extension PathPolicy {
    /// The warning that `folder` stays, since a worktree's commits may be in a
    /// part of it that couldn't be read.
    func unsearched(_ folder: String) -> String {
        "Skipped \(self.tilde(folder)): Pengki couldn't look all through it for git worktrees."
    }
}
