import Darwin

/// A folder made again, empty, for what comes back into it. Its parent is
/// opened once, refusing a symlink anywhere along the way, and the folder is
/// made and removed from there, so a link put in the parent's place meanwhile
/// leads neither elsewhere.
struct RemadeFolder: ~Copyable {
    private let parent: Int32
    private let name: String

    /// Makes one folder, and never replaces anything, not even a broken link;
    /// nil when it can't.
    init?(_ path: String) {
        let name = FileSystem.basename(path)
        let parent = unsafe open(
            FileSystem.dirname(path),
            O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC,
        )
        guard parent >= 0 else {
            return nil
        }
        guard unsafe mkdirat(parent, name, 0o755) == 0 else {
            close(parent)
            return nil
        }

        self.parent = parent
        self.name = name
    }

    deinit {
        close(self.parent)
    }

    /// Takes the folder away again, unless something is inside it.
    func removeIfEmpty() {
        _ = unsafe unlinkat(self.parent, self.name, AT_REMOVEDIR)
    }
}
