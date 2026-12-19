/// A folder the project search stopped waiting on once its time limit
/// passed, as when macOS waits for someone to allow access to it.
struct StuckFolder {
    let path: String

    /// The warning, naming the folder and where to allow access to it.
    func warning(policy: PathPolicy) -> String {
        "The search didn't finish: \(policy.tilde(self.path)) took too long to read. If macOS asked for access "
            + "to it, allow it in System Settings > Privacy & Security > Files & Folders."
    }
}
