import Foundation
import PengkiKit
import System

/// Project folders as macOS shows them to an app someone didn't allow to
/// read them: each refuses the walk.
struct RefusingWalk: FolderWalking {
    func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision) {
        _ = visit(FileTree.Entry(
            path: root,
            name: URL(fileURLWithPath: root).lastPathComponent,
            level: 0,
            kind: .unreadable,
            error: .notPermitted,
        ))
    }
}
