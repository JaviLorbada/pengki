/// Tells the clones SwiftPM and Xcode make as they resolve packages from
/// someone's own repositories, in a folder that may hold both. A package is
/// cloned bare into `repositories/<name>-<8 hex digits>` and checked out from
/// there into `checkouts/<name>` next to it, so each vouches for the other
/// when it is what its name says: a bare repository, and one with a `.git`.
/// The names alone say nothing: they may be anyone's.
struct PackageClones: Sendable {
    /// The folder being searched. What is around it says nothing.
    let folder: String
    private let files: any FileSystemAccess

    private let checkouts = "checkouts"
    private let clones = "repositories"

    init(folder: String, files: any FileSystemAccess = LiveFileSystem()) {
        self.folder = folder
        self.files = files
    }

    /// Whether the `.git` at `path` is a package's: the folder of its own
    /// checkout, or the file of one of its submodules. Any other in there,
    /// such as a linked worktree's, is a repository someone made. So is one
    /// someone made a worktree from: it has the history of that worktree,
    /// wherever that is.
    func isCheckout(_ path: String) -> Bool {
        var checkout = FileSystem.dirname(path)
        if self.isPackage(checkout) {
            return self.isRealDirectory(path) && !self.hasWorktreesElsewhere(path)
        }

        while checkout.hasBytePrefix("\(self.folder)/") {
            checkout = FileSystem.dirname(checkout)
            if self.isPackage(checkout) {
                return self.isSubmodule(path, of: checkout)
            }
        }
        return false
    }

    /// Whether git keeps what the `.git` file at `path` names with the
    /// submodules of `checkout`. A worktree of a submodule is kept there
    /// too, with a `commondir` that leads to the submodule.
    private func isSubmodule(_ path: String, of checkout: String) -> Bool {
        guard let file = GitFile(path),
              let gitFolder = FileSystem.physicalDirectory(file.gitFolder),
              let modules = FileSystem.physicalDirectory("\(checkout)/.git/modules")
        else {
            return false
        }

        return gitFolder.hasBytePrefix("\(modules)/") && !FileSystem.existsOrIsSymlink("\(gitFolder)/commondir")
    }

    /// Whether `gitFolder`, or a submodule's in it, has the history of a
    /// worktree outside the folder, or that can't be told. Git keeps a
    /// `gitdir` for each, which names the worktree's `.git`: one that is in the
    /// folder counts by itself.
    private func hasWorktreesElsewhere(_ gitFolder: String) -> Bool {
        guard let kept = RepositoryFolder(path: gitFolder).linkedWorktrees else {
            return true
        }

        let folder = FileSystem.resolved(self.folder)
        return kept.contains { name in
            guard let git = GitFile("\(gitFolder)/worktrees/\(name)/gitdir", key: "")?.gitFolder,
                  FileSystem.exists(git)
            else {
                return true
            }

            // Where the worktree is: its `.git` may be a link to somewhere else.
            return !FileSystem.resolved(FileSystem.dirname(git)).hasBytePrefix("\(folder)/")
        } || self.haveWorktreesElsewhere("\(gitFolder)/modules")
    }

    /// The same of the submodules git keeps in `modules`, which stay there once
    /// git let one go. "Vendor/Library" is one in a folder of its own.
    private func haveWorktreesElsewhere(_ modules: String) -> Bool {
        // One that lists its names may still not say what they are.
        let listing = self.files.listing(modules)
        guard listing.isWhole, !FileSystem.isClosedFolder(modules) else {
            return true
        }

        let folders = listing.names.map { "\(modules)/\($0)" }
        return folders.filter { FileSystem.mayBeDirectory($0) && !FileSystem.isSymlink($0) }.contains { folder in
            // "Vendor/HEAD" may be one too. In an old repository it is a link,
            // to a branch git may have packed.
            let head = "\(folder)/HEAD"
            return FileSystem.existsOrIsSymlink(head) && !self.isRealDirectory(head)
                ? self.hasWorktreesElsewhere(folder)
                : self.haveWorktreesElsewhere(folder)
        }
    }

    /// Whether `checkout` is in `checkouts`, with its bare clone next to that.
    private func isPackage(_ checkout: String) -> Bool {
        let parent = FileSystem.dirname(checkout)
        guard self.isInside(parent, named: self.checkouts) else {
            return false
        }

        let name = FileSystem.basename(checkout)
        let clones = "\(FileSystem.dirname(parent))/\(self.clones)"
        return FileSystem.childNames(clones).contains { clone in
            self.package(ofClone: clone)?.bytesEqual(name) == true && self.isBare("\(clones)/\(clone)")
        }
    }

    /// Whether the bare repository at `path` is the clone of a package that
    /// is checked out, and nobody made a worktree elsewhere from it.
    func isClone(_ path: String) -> Bool {
        let parent = FileSystem.dirname(path)
        guard self.isInside(parent, named: self.clones),
              let package = self.package(ofClone: FileSystem.basename(path))
        else {
            return false
        }

        return self.isRealDirectory("\(FileSystem.dirname(parent))/\(self.checkouts)/\(package)/.git")
            && !self.hasWorktreesElsewhere(path)
    }

    /// Whether git finds a repository in `path` itself, without a `.git`.
    private func isBare(_ path: String) -> Bool {
        FileSystem.exists("\(path)/HEAD") && self.isRealDirectory("\(path)/objects")
            && self.isRealDirectory("\(path)/refs")
    }

    private func isRealDirectory(_ path: String) -> Bool {
        FileSystem.isDirectory(path) && !FileSystem.isSymlink(path)
    }

    private func isInside(_ path: String, named name: String) -> Bool {
        path.hasBytePrefix("\(self.folder)/") && FileSystem.basename(path).bytesEqual(name)
    }

    /// The package a clone's folder is named after: `parser` for
    /// `parser-09d89c53`.
    private func package(ofClone name: String) -> String? {
        guard let dash = name.lastIndex(of: "-"), dash > name.startIndex else {
            return nil
        }

        let hash = name[name.index(after: dash)...]
        return hash.utf8.count == 8 && hash.allSatisfy(\.isHexDigit) ? String(name[..<dash]) : nil
    }
}
