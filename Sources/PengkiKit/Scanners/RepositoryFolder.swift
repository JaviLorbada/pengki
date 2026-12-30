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
        self.mayShareAnother(environment: environment) || !self.hasOwnRepository || self.keepsLinkedWorktrees
    }

    /// The same once git couldn't list them. A `.git` it doesn't take for a
    /// repository, with nothing kept for a worktree, has none to miss.
    func mayMissLinkedWorktrees(environment: [String: String]) -> Bool {
        self.asGitReads.contains { $0.mayShareAnother(environment: environment) || $0.keepsLinkedWorktrees }
    }

    /// Whether git's list may be short, though it didn't fail: it leaves out,
    /// without a word, each worktree whose `gitdir` it can't read. A
    /// `commondir` makes that another repository's worktrees.
    var mayHideLinkedWorktrees: Bool {
        let named = GitFile("\(self.gitFolder)/commondir", key: "").map { [RepositoryFolder(path: $0.gitFolder)] }
        return (named ?? self.asGitReads).contains { folder in
            guard let kept = folder.linkedWorktrees else {
                return true
            }

            return kept.contains { FileSystem.isUnreadable("\(folder.worktreesFolder)/\($0)/gitdir") }
        }
    }

    /// This one and, past each `.git` git doesn't take for a repository, the
    /// closest above it, where git goes on to.
    private var asGitReads: [RepositoryFolder] {
        guard FileSystem.isDirectory(self.gitFolder), !self.hasOwnRepository else {
            return [self]
        }

        var folder = self.path
        while folder != "/" {
            folder = FileSystem.dirname(folder)
            if FileSystem.existsOrIsSymlink("\(folder)/.git") {
                return [self] + RepositoryFolder(path: folder).asGitReads
            }
        }
        return [self]
    }

    /// Whether it is a linked worktree, which its `.git` file says, or its
    /// `.git` is a link to what git keeps for one. Nil when something is
    /// there that can't be read, so it may be one.
    var isLinkedWorktree: Bool? {
        // Git follows a link here too.
        let git = FileSystem.resolved(self.gitFolder)
        guard !FileSystem.isDirectory(git) else {
            return FileSystem.existsOrIsSymlink("\(git)/commondir")
        }
        guard FileSystem.isRegularFile(git) else {
            return FileSystem.lookupFailure(git, followingLinks: true) == nil ? false : nil
        }

        // Git starts from this folder, not from where the link leads.
        return FileSystem.gitText(of: git).flatMap { text in
            GitFile(text: text, of: self.gitFolder).map(\.isLinkedWorktrees) ?? false
        }
    }

    /// Whether git may read another repository's folder for this one: the
    /// environment names it, or a `commondir` does.
    private func mayShareAnother(environment: [String: String]) -> Bool {
        GitTracking.repositoryVariables.contains { environment[$0] != nil }
            || FileSystem.existsOrIsSymlink("\(self.gitFolder)/commondir")
    }

    /// Whether git keeps something here for a linked worktree, or that can't
    /// be told. A folder without a `.git` is a repository a worktree led to.
    private var keepsLinkedWorktrees: Bool {
        guard FileSystem.isDirectory(self.gitFolder) else {
            return true
        }

        return self.linkedWorktrees?.isEmpty != true
    }

    /// Where git keeps something for each linked worktree. A folder without a
    /// `.git` is a bare repository.
    private var worktreesFolder: String {
        "\(FileSystem.isDirectory(self.gitFolder) ? self.gitFolder : self.path)/worktrees"
    }

    /// What is in there, or nil when that can't be told.
    private var linkedWorktrees: [String]? {
        // Foundation says that what is in a closed folder doesn't exist.
        guard !FileSystem.isUnreadable(self.worktreesFolder) else {
            return nil
        }

        do {
            return try FileManager.default.contentsOfDirectory(atPath: self.worktreesFolder)
        } catch CocoaError.fileReadNoSuchFile {
            return []
        } catch {
            return nil
        }
    }

    /// Whether git takes the `.git` for a repository, by the checks of its
    /// own `is_git_directory`: past one that isn't, it goes on to the folders
    /// above.
    private var hasOwnRepository: Bool {
        !FileSystem.isSymlink(self.gitFolder)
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
