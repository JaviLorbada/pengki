@testable import PengkiKit

/// A git that tracks nothing, and runs `onAsk` when asked, for a test to
/// change the disk between a clean's checks and the clean.
struct HookedGit: GitClient {
    let onAsk: @Sendable () -> Void

    func trackedFiles(in _: String, named _: String, ignoring _: [String]) -> String? {
        self.onAsk()
        return ""
    }

    func worktreeList(in _: String) -> String? {
        nil
    }

    func status(in _: String) -> String? {
        nil
    }

    func newFiles(in _: String) -> String? {
        nil
    }

    func refsContainingHead(in _: String) -> String? {
        nil
    }

    func commitsOnNoBranch(in _: String) -> Int? {
        nil
    }

    func commit(_: String, in _: String) -> String? {
        nil
    }

    func headCommitTime(in _: String) -> String? {
        nil
    }

    func removeWorktree(_: String, from _: String) -> Bool {
        false
    }

    func make(_: GitWorktreeChange) -> Bool {
        false
    }
}
