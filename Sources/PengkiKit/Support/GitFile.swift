/// A `.git` that is a file, as a linked worktree and a submodule have: it
/// names the folder git keeps for them somewhere else.
struct GitFile {
    /// The folder it names, not resolved: it may hold `..`, or be gone.
    let gitFolder: String

    /// Nil when `path` isn't such a file, or can't be read.
    init?(_ path: String) {
        guard let line = FileSystem.firstLine(of: path) else {
            return nil
        }

        self.init(line: line, of: path)
    }

    /// Nil when `line`, the first of the file at `path`, names no folder.
    init?(line: String, of path: String) {
        let key = "gitdir: "
        guard line.hasPrefix(key) else {
            return nil
        }

        let named = String(line.dropFirst(key.count))
        self.gitFolder = named.hasPrefix("/") ? named : "\(FileSystem.dirname(path))/\(named)"
    }

    /// Whether it is a linked worktree's: git keeps those folders in a
    /// repository's `worktrees`, and a submodule's elsewhere.
    var isLinkedWorktrees: Bool {
        FileSystem.basename(FileSystem.dirname(self.gitFolder)) == "worktrees"
    }
}
