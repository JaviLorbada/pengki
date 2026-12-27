@testable import PengkiKit

/// Walks a folder, and runs `afterWalk` once it has been through it, for a
/// test to change the disk while a search is on.
struct HookedWalk: FolderWalking {
    let afterWalk: @Sendable () -> Void

    func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision) {
        FileTree().walk(root, visit)
        self.afterWalk()
    }
}
