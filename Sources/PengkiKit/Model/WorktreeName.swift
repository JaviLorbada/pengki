/// What a worktree is called: its folder's name, with its parent's when it is
/// just the repository's name, as when a tool keeps each task's checkout in a
/// folder of its own: `fix-login/App` rather than `App`.
struct WorktreeName {
    let text: String

    init(path: String, repository: String) {
        let folder = FileSystem.basename(path)
        self.text = folder == FileSystem.basename(repository)
            ? "\(FileSystem.basename(FileSystem.dirname(path)))/\(folder)"
            : folder
    }
}
