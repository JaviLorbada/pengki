/// A folder macOS kept the project search from: one it didn't allow the
/// search to read, or one the search stopped waiting on once its time limit
/// passed, as when macOS waits for someone to allow access to it.
enum GuardedFolder {
    case refused(String)
    case waited(String)
    case closed(String)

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
            "Couldn't open \(policy.tilde(folder)), so build folders in it may be missing."
        }
    }
}
