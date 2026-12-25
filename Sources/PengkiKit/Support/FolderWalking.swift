/// Walking a folder the way `find` does: `FolderTree` on the disk, or a
/// test's folders that never answer or can't be read.
public protocol FolderWalking: Sendable {
    /// Hands `visit` at least every folder and `.git` under `root`, `root`
    /// first, and follows what it decides at each.
    func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision)
}
