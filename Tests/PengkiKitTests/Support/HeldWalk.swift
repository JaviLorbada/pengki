import Dispatch
@testable import PengkiKit

/// Walks a folder to its end, and doesn't return until a test lets it.
final class HeldWalk: FolderWalking {
    private let reachedEnd = AsyncStream<Void>.makeStream()
    private let release = DispatchSemaphore(value: 0)

    func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision) {
        FileTree().walk(root, visit)
        self.reachedEnd.continuation.finish()
        self.release.wait()
    }

    /// Returns once the walk has been through everything.
    func waitForEnd() async {
        for await _ in self.reachedEnd.stream {}
    }

    /// Lets the walk return.
    func letGo() {
        self.release.signal()
    }
}
