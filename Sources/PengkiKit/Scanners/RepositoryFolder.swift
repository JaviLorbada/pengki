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

    /// Whether `HEAD` names a branch or, detached, a commit.
    private var hasHead: Bool {
        guard let data = FileManager.default.contents(atPath: "\(self.gitFolder)/HEAD") else {
            return false
        }

        let head = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .newlines)
        return head.hasPrefix("ref: refs/") || ([40, 64].contains(head.utf8.count) && head.allSatisfy(\.isHexDigit))
    }
}
