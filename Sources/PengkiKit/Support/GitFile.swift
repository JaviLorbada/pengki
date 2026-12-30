import System

/// A `.git` that is a file, as a linked worktree and a submodule have: it
/// names the folder git keeps for them somewhere else.
struct GitFile {
    /// The folder it names, as it is written: it may hold `..`, or be gone.
    let gitFolder: String

    /// Nil when `path` isn't such a file, or can't be read.
    init?(_ path: String) {
        guard !FileSystem.isSymlink(path), let text = FileSystem.gitText(of: path) else {
            return nil
        }

        self.init(text: text, of: path)
    }

    /// Nil when `text`, what the file at `path` holds, names no folder.
    init?(text: String, of path: String) {
        let key = "gitdir: "
        guard text.hasPrefix(key) else {
            return nil
        }

        let named = String(text.dropFirst(key.count))
        self.gitFolder = named.hasPrefix("/") ? named : "\(FileSystem.dirname(path))/\(named)"
    }

    /// Whether it is a linked worktree's: git keeps those folders in a
    /// repository's `worktrees`, and a submodule's elsewhere. One reached
    /// through a link is told by its `commondir`, which a submodule's lacks.
    /// Nil when that can't be looked at.
    var isLinkedWorktrees: Bool? {
        // By its path alone, without `.`, `..` or spare slashes: it may be gone.
        let normalized = FilePath(self.gitFolder).lexicallyNormalized().string
        if FileSystem.basename(FileSystem.dirname(normalized)).lowercased() == "worktrees" {
            return true
        }

        let commondir = "\(self.gitFolder)/commondir"
        return FileSystem.lookupFailure(commondir) == nil ? FileSystem.existsOrIsSymlink(commondir) : nil
    }
}
