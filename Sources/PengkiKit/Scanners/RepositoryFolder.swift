import Foundation

/// A folder with a git repository, read without starting git.
struct RepositoryFolder {
    let path: String

    private var gitFolder: String {
        "\(self.path)/.git"
    }

    /// Whether `git worktree list`, run in the folder with `environment`,
    /// could name a linked worktree. Git keeps something in the repository's
    /// `worktrees` folder for each one, so without any there is nothing to
    /// ask. Only then false: true whenever git may be reading another
    /// repository, or the folder can't be read.
    func mayHaveLinkedWorktrees(environment: [String: String]) -> Bool {
        guard !GitTracking.repositoryVariables.contains(where: { environment[$0] != nil }),
              self.hasOwnRepository
        else {
            return true
        }

        do {
            return try !FileManager.default.contentsOfDirectory(atPath: "\(self.gitFolder)/worktrees").isEmpty
        } catch CocoaError.fileReadNoSuchFile {
            return false
        } catch {
            return true
        }
    }

    /// Whether it is a linked worktree, which its `.git` file says, or its
    /// `.git` is a link to what git keeps for one. Nil when something is
    /// there that can't be read, so it may be one. Follows links, as git does.
    var isLinkedWorktree: Bool? {
        guard !FileSystem.isDirectory(self.gitFolder) else {
            let commondir = "\(self.gitFolder)/commondir"
            return FileSystem.lookupFailure(commondir) == nil ? FileSystem.existsOrIsSymlink(commondir) : nil
        }
        guard FileSystem.isRegularFile(self.gitFolder) else {
            return FileSystem.lookupFailure(self.gitFolder, followingLinks: true) == nil ? false : nil
        }
        guard let text = FileSystem.gitText(of: self.gitFolder) else {
            return nil
        }

        return GitFile(text: text, of: self.gitFolder).map(\.isLinkedWorktrees) ?? false
    }

    /// Whether git takes the `.git` for a repository, by the checks of its
    /// own `is_git_directory`: past one that isn't, it goes on to the folders
    /// above. A `commondir` sends it to another repository's folder.
    private var hasOwnRepository: Bool {
        !FileSystem.isSymlink(self.gitFolder)
            && !FileSystem.existsOrIsSymlink("\(self.gitFolder)/commondir")
            && FileManager.default.isExecutableFile(atPath: "\(self.gitFolder)/objects")
            && FileManager.default.isExecutableFile(atPath: "\(self.gitFolder)/refs")
            && self.hasHead
    }

    /// Whether `HEAD` names a branch or, detached, a commit, from its first
    /// character, as git reads it. A symlink isn't read: git goes by where it
    /// points, not by what is there.
    private var hasHead: Bool {
        let path = "\(self.gitFolder)/HEAD"
        guard !FileSystem.isSymlink(path), let data = FileManager.default.contents(atPath: path) else {
            return false
        }

        let head = String(decoding: data, as: UTF8.self).prefix { !$0.isNewline }
        return head.hasPrefix("ref: refs/") || ([40, 64].contains(head.utf8.count) && head.allSatisfy(\.isHexDigit))
    }
}
