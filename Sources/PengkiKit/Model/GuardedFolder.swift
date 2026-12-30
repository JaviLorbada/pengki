/// A folder the project search was kept from: one macOS didn't allow it to
/// read, one it stopped waiting on once its time limit passed, as when macOS
/// waits for someone to allow access to it, one that is closed, or one that
/// may be a git worktree.
enum GuardedFolder: Hashable {
    case refused(String)
    case waited(String)
    case closed(String)
    case unreadGit(String)

    /// The warning, naming the folder and where to allow access to it.
    func warning(policy: PathPolicy) -> String {
        let settings = "System Settings > Privacy & Security > Files & Folders"
        return switch self {
        case let .refused(folder):
            "Skipped \(policy.tilde(folder)): macOS didn't allow access to it. Allow it in \(settings)."
        case let .waited(folder):
            "The search didn't finish: \(policy.tilde(folder)) took too long to read. If macOS asked for access "
                + "to it, allow it in \(settings)."
        case let .closed(folder):
            "Couldn't open \(policy.tilde(folder)), so build folders may be missing."
        case let .unreadGit(folder):
            "Skipped \(policy.tilde(folder)): Pengki couldn't read its .git, so it may be a git worktree."
        }
    }
}
