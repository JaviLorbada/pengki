/// Walking a folder the way `find` does: `FileTree` on the disk, or a test's
/// folders that never answer or can't be read.
public protocol FolderWalking: Sendable {
    /// Hands `visit` every entry under `root`, `root` first, and follows
    /// what it decides at each.
    func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision)
}
