import System
@testable import PengkiKit

/// Project folders as macOS shows them to someone who didn't allow access
/// to them: each refuses the walk.
struct RefusingWalk: FolderWalking {
    func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision) {
        _ = visit(FileTree.Entry(
            path: root,
            name: FileSystem.basename(root),
            level: 0,
            kind: .unreadable,
            error: .notPermitted,
        ))
    }
}
