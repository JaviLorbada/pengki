import Dispatch
@testable import PengkiKit

/// The disk as it is, except that a walk of `stuck` never answers until the
/// test lets it go, as when macOS waits for someone to allow access to it.
final class StuckWalk: FolderWalking {
    private let stuck: String
    private let release = DispatchSemaphore(value: 0)

    init(stuck: String) {
        self.stuck = stuck
    }

    func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision) {
        if root == self.stuck {
            self.release.wait()
        } else {
            FileTree().walk(root, visit)
        }
    }

    /// Lets the stuck walk end.
    func letGo() {
        self.release.signal()
    }
}
