/// Which git repositories a folder is or holds, asked before a clean that
/// would take their edits and commits too.
public enum RepositoryFinding: Sendable, Equatable {
    case notFound
    /// Every one: whether the folder is one itself, and those inside it, by
    /// their paths below it, sorted.
    case found(itself: Bool, inside: [String])
    /// The search was stopped, or couldn't read all of the folder, so there
    /// may be one it didn't see.
    case unknown
}
