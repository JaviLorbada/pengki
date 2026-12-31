import System

/// A file in which git names a folder it keeps somewhere else: a `.git` that
/// is a file, as a linked worktree and a submodule have, or a `commondir`.
struct GitFile {
    /// The folder it names, as it is written: it may hold `..`, or be gone.
    let gitFolder: String

    /// Nil when `path` isn't such a file, or can't be read. A `commondir`
    /// has nothing before the folder: its `key` is empty.
    init?(_ path: String, key: String = "gitdir: ") {
        guard let text = FileSystem.gitText(of: path) else {
            return nil
        }

        self.init(text: text, of: path, key: key)
    }

    /// Nil when `text`, what the file at `path` holds, names no folder. Git
    /// reads it to the first null, and a crash may leave nothing before that.
    init?(text: String, of path: String, key: String = "gitdir: ") {
        guard text.hasPrefix(key) else {
            return nil
        }

        let named = String(text.dropFirst(key.count).prefix { $0 != "\0" })
        guard !named.isEmpty else {
            return nil
        }

        self.gitFolder = named.hasPrefix("/") ? named : "\(FileSystem.dirname(path))/\(named)"
    }

    /// The folder by its path alone, without `.`, `..` or spare slashes. Past
    /// a link that may be another folder, so nothing is read from it.
    var normalized: String {
        FilePath(self.gitFolder).lexicallyNormalized().string
    }

    /// Whether it is a linked worktree's: git keeps those folders in a
    /// repository's `worktrees`, and a submodule's elsewhere. One reached
    /// through a link is told by its `commondir`, which a submodule's lacks.
    /// Nil when that can't be looked at.
    var isLinkedWorktrees: Bool? {
        if FileSystem.basename(FileSystem.dirname(self.normalized)).lowercased() == "worktrees" {
            return true
        }

        let commondir = "\(self.gitFolder)/commondir"
        return FileSystem.lookupFailure(commondir) == nil ? FileSystem.existsOrIsSymlink(commondir) : nil
    }
}
